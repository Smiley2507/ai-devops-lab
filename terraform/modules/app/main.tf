data "aws_region" "current" {}

data "aws_ssm_parameter" "al2023_ami" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

ephemeral "random_password" "chaos_token" {
  length  = 32
  special = false
}

resource "aws_ssm_parameter" "chaos_token" {
  name             = "/${var.name}/chaos-token"
  description      = "Shared secret required by the app's /chaos endpoints."
  type             = "SecureString"
  value_wo         = ephemeral.random_password.chaos_token.result
  value_wo_version = 1
}

module "alb" {
  source  = "terraform-aws-modules/alb/aws"
  version = "~> 10.5"

  name                       = var.name
  vpc_id                     = var.vpc_id
  subnets                    = var.public_subnets
  enable_deletion_protection = false
  drop_invalid_header_fields = true

  security_group_ingress_rules = {
    for i, cidr in var.allowed_ingress_cidrs : "http_${i}" => {
      from_port   = 80
      to_port     = 80
      ip_protocol = "tcp"
      cidr_ipv4   = cidr
    }
  }

  security_group_egress_rules = {
    app = {
      from_port   = var.app_port
      to_port     = var.app_port
      ip_protocol = "tcp"
      cidr_ipv4   = var.vpc_cidr
    }
  }

  # HTTP only: the lab has no domain or certificate. Add an HTTPS listener with ACM for real traffic.
  listeners = {
    http = {
      port     = 80
      protocol = "HTTP"
      forward = {
        target_group_key = "app"
      }
    }
  }

  target_groups = {
    app = {
      name_prefix          = "app-"
      protocol             = "HTTP"
      port                 = var.app_port
      target_type          = "instance"
      deregistration_delay = 30
      create_attachment    = false

      health_check = {
        path                = "/health"
        matcher             = "200"
        interval            = 15
        healthy_threshold   = 2
        unhealthy_threshold = 3
      }
    }
  }
}

resource "aws_security_group" "app" {
  name_prefix = "${var.name}-app-"
  description = "Web servers: app traffic from the ALB only"
  vpc_id      = var.vpc_id

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_vpc_security_group_ingress_rule" "app_from_alb" {
  security_group_id            = aws_security_group.app.id
  description                  = "App port from the ALB"
  referenced_security_group_id = module.alb.security_group_id
  from_port                    = var.app_port
  to_port                      = var.app_port
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "app_https" {
  security_group_id = aws_security_group.app.id
  description       = "HTTPS to AWS APIs (SSM, CloudWatch) through the NAT gateway"
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
}

module "asg" {
  source  = "terraform-aws-modules/autoscaling/aws"
  version = "~> 9.3"

  name                = var.name
  vpc_zone_identifier = var.private_subnets
  min_size            = var.min_size
  max_size            = var.max_size
  desired_capacity    = var.min_size

  # The remediation Lambda changes desired capacity at runtime; Terraform must not revert it.
  ignore_desired_capacity_changes = true

  health_check_type         = "ELB"
  health_check_grace_period = 120
  default_instance_warmup   = 60

  image_id          = nonsensitive(data.aws_ssm_parameter.al2023_ami.value)
  instance_type     = var.instance_type
  security_groups   = [aws_security_group.app.id]
  enable_monitoring = true
  enabled_metrics   = ["GroupDesiredCapacity", "GroupInServiceInstances"]

  user_data = base64encode(templatefile("${path.module}/user_data.sh.tftpl", {
    app_source_b64  = base64encode(var.app_source)
    app_port        = var.app_port
    region          = data.aws_region.current.region
    token_parameter = aws_ssm_parameter.chaos_token.name
  }))

  block_device_mappings = [{
    device_name = "/dev/xvda"
    ebs = {
      volume_size           = 8
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }]

  create_iam_instance_profile = true
  iam_role_name               = "${var.name}-app"
  iam_role_description        = "Web servers: SSM management and chaos token read"
  iam_role_policies = {
    ssm = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
  }

  traffic_source_attachments = {
    alb = {
      traffic_source_identifier = module.alb.target_groups["app"].arn
      traffic_source_type       = "elbv2"
    }
  }

  instance_refresh = {
    strategy = "Rolling"
    preferences = {
      min_healthy_percentage = 50
      instance_warmup        = 60
    }
  }

  scaling_policies = {
    cpu-target-tracking = {
      policy_type = "TargetTrackingScaling"
      target_tracking_configuration = {
        predefined_metric_specification = {
          predefined_metric_type = "ASGAverageCPUUtilization"
        }
        target_value = 70
      }
    }
  }

  tags = var.tags
}
