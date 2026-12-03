data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  name = var.project
  azs  = slice(data.aws_availability_zones.available.names, 0, 2)

  # DevOps Guru discovers resources by this tag key; the casing must match the resource collection.
  devops_guru_tag_key = "DevOps-Guru-App"

  tags = {
    Project                     = var.project
    Environment                 = var.environment
    ManagedBy                   = "terraform"
    (local.devops_guru_tag_key) = var.project
  }
}

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.9"

  name = local.name
  cidr = var.vpc_cidr
  azs  = local.azs

  public_subnets  = [for i, _ in local.azs : cidrsubnet(var.vpc_cidr, 8, i)]
  private_subnets = [for i, _ in local.azs : cidrsubnet(var.vpc_cidr, 8, i + 10)]

  enable_nat_gateway = true
  single_nat_gateway = true

  enable_flow_log                                 = true
  create_flow_log_cloudwatch_log_group            = true
  create_flow_log_cloudwatch_iam_role             = true
  flow_log_cloudwatch_log_group_retention_in_days = 7
  vpc_flow_log_iam_role_name                      = "${local.name}-vpc-flow-log"
  vpc_flow_log_iam_policy_name                    = "${local.name}-vpc-flow-log"
}

module "app" {
  source = "./modules/app"

  name                  = local.name
  vpc_id                = module.vpc.vpc_id
  vpc_cidr              = module.vpc.vpc_cidr_block
  public_subnets        = module.vpc.public_subnets
  private_subnets       = module.vpc.private_subnets
  allowed_ingress_cidrs = var.allowed_ingress_cidrs
  instance_type         = var.instance_type
  min_size              = var.asg_min_size
  max_size              = var.asg_max_size
  app_source            = file("${path.root}/../app/app.py")
  tags                  = local.tags
}

module "monitoring" {
  source = "./modules/monitoring"

  name                    = local.name
  alb_arn_suffix          = module.app.alb_arn_suffix
  target_group_arn_suffix = module.app.target_group_arn_suffix
  asg_name                = module.app.asg_name
  error_rate_threshold    = var.error_rate_threshold
  escalation_minutes      = var.escalation_minutes
  alert_email             = var.alert_email
}

module "remediation" {
  source = "./modules/remediation"

  name               = local.name
  alarm_name         = module.monitoring.self_heal_alarm_name
  asg_name           = module.app.asg_name
  asg_arn            = module.app.asg_arn
  alerts_topic_arn   = module.monitoring.alerts_topic_arn
  alerts_kms_key_arn = module.monitoring.alerts_kms_key_arn
  source_file        = "${path.root}/../remediation/handler.py"
}

module "devops_guru" {
  source = "./modules/devops-guru"
  count  = var.enable_devops_guru ? 1 : 0

  tag_key          = local.devops_guru_tag_key
  tag_value        = var.project
  alerts_topic_arn = module.monitoring.alerts_topic_arn
}
