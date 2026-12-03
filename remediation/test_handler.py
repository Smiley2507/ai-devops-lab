import os
import sys
import unittest
from unittest import mock

os.environ.update(ASG_NAME="asg", SNS_TOPIC_ARN="arn:aws:sns:us-east-1:111122223333:alerts")
sys.modules["boto3"] = mock.MagicMock()

import handler  # noqa: E402

EVENT = {"detail": {"alarmName": "techstream-error-rate-self-heal", "state": {"value": "ALARM", "reason": "x"}}}


def group(desired, max_size):
    return {
        "AutoScalingGroups": [{
            "DesiredCapacity": desired,
            "MaxSize": max_size,
            "Instances": [
                {"InstanceId": "i-1", "LifecycleState": "InService"},
                {"InstanceId": "i-2", "LifecycleState": "Terminating"},
            ],
        }]
    }


class HandlerTest(unittest.TestCase):
    def setUp(self):
        handler.autoscaling.reset_mock()
        handler.ssm.reset_mock()
        handler.ssm.send_command.return_value = {"Command": {"CommandId": "cmd-1"}}

    def test_restarts_in_service_instances_and_scales_out(self):
        handler.autoscaling.describe_auto_scaling_groups.return_value = group(2, 4)
        result = handler.handler(EVENT, None)
        self.assertEqual(handler.ssm.send_command.call_args.kwargs["InstanceIds"], ["i-1"])
        handler.autoscaling.set_desired_capacity.assert_called_once_with(
            AutoScalingGroupName="asg", DesiredCapacity=3, HonorCooldown=False
        )
        self.assertEqual(result["desired_capacity"], {"before": 2, "after": 3})

    def test_does_not_scale_past_max(self):
        handler.autoscaling.describe_auto_scaling_groups.return_value = group(4, 4)
        handler.handler(EVENT, None)
        handler.autoscaling.set_desired_capacity.assert_not_called()


if __name__ == "__main__":
    unittest.main()
