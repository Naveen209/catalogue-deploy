module "catalogue_instance" {
    source  = "terraform-aws-modules/ec2-instance/aws"
    ami = data.aws_ami.ami.id
    key_name = "DevOps_AWS"
    instance_type = "t3.micro"
    create_security_group = false
    subnet_id = local.private_subnet_id
    vpc_security_group_ids = [data.aws_ssm_parameter.catalogue_sg.value]
    # user_data = file("catalogue.sh")
    tags = merge(
    {
        Name = "${var.project_name}-catalogue-${var.Environment}"
    },var.common_tags
  )
  
}

resource "aws_route53_record" "catalogue" {
  zone_id = var.zone_id
  name    = "${var.common_tags.component}-${var.common_tags.env}"
  type    = "A"
  ttl     = 300
  records = [module.catalogue_instance.private_ip]
}


# Execute remote commands using built-in terraform_data
resource "null_resource" "cluster" {
  # Accepts any data type (maps, lists, strings)
  triggers = {
    instance_id = module.catalogue_instance.id
  }

  connection {
    type        = "ssh"
    user        = var.ssh_user # Use "ubuntu" for Ubuntu, "ec2-user" for Amazon Linux / CentOS
    private_key = file("C:/Users/navee/Downloads/DevOps_AWS.pem")
    host        = module.catalogue_instance.private_ip
  }

  provisioner "file" {
    source      = "catalogue.sh" # Local file path
    destination = "/tmp/catalogue.sh"           # Remote path (use /tmp so the SSH user has write access)
  }

  provisioner "remote-exec" {
    inline = [
      "sudo chmod +x /tmp/catalogue.sh",
      "sudo sh /tmp/catalogue.sh ${var.app_version}"
    ]
  }
}

#Stop instance to get AMI details
resource "aws_ec2_instance_state" "stop_catalogue" {
  instance_id = module.catalogue_instance.id
  state       = "stopped"

  depends_on = [null_resource.cluster]
}

# 2. Create a  AMI from the stopped instance
resource "aws_ami_from_instance" "catalogue_ami" {
  name               = "${var.project_name}-${var.common_tags.component}-${var.app_version}-${formatdate("YYYY-MM-DD-hh-mm", timestamp())}"
  source_instance_id = module.catalogue_instance.id

  tags = merge(
    {
      Name = "${var.project_name}-${var.common_tags.component}-${var.app_version}"
    },
    var.common_tags
  )
  depends_on = [aws_ec2_instance_state.stop_catalogue]
}

#3. Terminate the temporary build instance after the Golden AMI is created
resource "null_resource" "terminate_catalogue" {
  triggers = {
    ami_id = aws_ami_from_instance.catalogue_ami.id
  }

  provisioner "local-exec" {
    command = "aws ec2 terminate-instances --instance-ids ${module.catalogue_instance.id}"
  }

  depends_on = [aws_ami_from_instance.catalogue_ami]
}


output "catalogue_ami_id" {
  value = aws_ami_from_instance.catalogue_ami.id
}


output "version" {
  value = var.app_version
}

resource "aws_lb_target_group" "catalogue" {
  name     = "${var.project_name}-${var.common_tags.Component}-${var.common_tags.env}"
  port     = 8080
  protocol = "HTTP"
  vpc_id   = data.aws_ssm_parameter.vpc_id.value

  health_check {
    enabled = true
    path = "/health"
    interval = 30
    healthy_threshold = 2
    unhealthy_threshold = 2
    port = 8080
    protocol = "HTTP"
    matcher = "200-299"
    timeout = 5
  }
}


resource "aws_launch_template" "catalogue" {
  name = "${var.project_name}-${var.common_tags.component}-${var.common_tags.env}"

  #AMI id should be the one we created now
  image_id = aws_ami_from_instance.catalogue_ami.id

  instance_initiated_shutdown_behavior = "terminate"

  instance_type = "t3.micro"
  key_name = "DevOps_AWS" 

  vpc_security_group_ids = [data.aws_ssm_parameter.catalogue_sg.value]

  tag_specifications {
    resource_type = "instance"

    tags = {
      Name = "${var.project_name}-${var.common_tags.component}-${var.common_tags.env}"
    }
  }
}

resource "aws_autoscaling_group" "catalogue" {
  name                      = "${var.project_name}-${var.common_tags.component}-${var.common_tags.env}"
  max_size                  = 5
  min_size                  = 2
  health_check_grace_period = 300
  health_check_type         = "ELB"
  desired_capacity          = 2
    target_group_arns = [aws_lb_target_group.catalogue.arn] 
  launch_template {
    id = aws_launch_template.catalogue.id
    version = "$Latest"
  }
  vpc_zone_identifier       = split(",", data.aws_ssm_parameter.private_subnet_ids.value)

  tag {
    key                 = "Name"
    value               = "Catalogue"
    propagate_at_launch = true
  }

  timeouts {
    delete = "1m"
  }
}

resource "aws_autoscaling_policy" "catalogue" {
  autoscaling_group_name = aws_autoscaling_group.catalogue.name
  name                   = "cpu"
  policy_type            = "TargetTrackingScaling"

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }

    target_value = 50.0
  }
}

resource "aws_lb_listener_rule" "catalogue" {
  listener_arn = data.aws_ssm_parameter.app_lb_listener_arn.value
  priority     = 5

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.catalogue.arn
  }

  condition {
    host_header {
      values = ["${var.common_tags.component}.app.${var.zone_name}"]
    }
  }

  tags = {
    Name = "${var.project_name}-${var.common_tags.component}-${var.common_tags.env}"
  }
}
