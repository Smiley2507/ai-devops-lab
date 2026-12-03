"""Self-heal: restart the app on every in-service instance, then add one instance (capped at max)."""

import json
import logging
import os

import boto3

log = logging.getLogger()
log.setLevel(logging.INFO)

ASG_NAME = os.environ["ASG_NAME"]
SNS_TOPIC_ARN = os.environ["SNS_TOPIC_ARN"]
SERVICE_NAME = os.environ.get("SERVICE_NAME", "app.service")

autoscaling = boto3.client("autoscaling")
ssm = boto3.client("ssm")
sns = boto3.client("sns")


def next_capacity(desired, max_size):
    return min(desired + 1, max_size)


def handler(event, _context):
    alarm = event["detail"]["alarmName"]
    reason = event["detail"]["state"].get("reason", "")
    log.info("self-heal triggered by %s: %s", alarm, reason)

    group = autoscaling.describe_auto_scaling_groups(AutoScalingGroupNames=[ASG_NAME])["AutoScalingGroups"][0]
    instance_ids = [i["InstanceId"] for i in group["Instances"] if i["LifecycleState"] == "InService"]

    command_id = None
    if instance_ids:
        command_id = ssm.send_command(
            InstanceIds=instance_ids,
            DocumentName="AWS-RunShellScript",
            Comment=f"Self-heal for {alarm}",
            Parameters={"commands": [f"systemctl restart {SERVICE_NAME}"]},
            TimeoutSeconds=60,
        )["Command"]["CommandId"]

    desired = group["DesiredCapacity"]
    target = next_capacity(desired, group["MaxSize"])
    if target > desired:
        autoscaling.set_desired_capacity(AutoScalingGroupName=ASG_NAME, DesiredCapacity=target, HonorCooldown=False)

    summary = {
        "alarm": alarm,
        "restarted_instances": instance_ids,
        "ssm_command_id": command_id,
        "desired_capacity": {"before": desired, "after": target},
    }
    log.info("self-heal actions: %s", json.dumps(summary))
    sns.publish(
        TopicArn=SNS_TOPIC_ARN,
        Subject=f"[self-heal] {alarm}"[:100],
        Message=json.dumps(summary, indent=2),
    )
    return summary
