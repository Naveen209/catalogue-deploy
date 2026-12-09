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

# 3. Terminate the temporary build instance after the Golden AMI is created
# resource "null_resource" "terminate_catalogue" {
#   triggers = {
#     ami_id = aws_ami_from_instance.catalogue_ami.id
#   }

#   provisioner "local-exec" {
#     command = "aws ec2 terminate-instances --instance-ids ${module.catalogue_instance.id} --region us-east-1"
#   }

#   depends_on = [aws_ami_from_instance.catalogue_ami]
# }


output "catalogue_ami_id" {
  value = aws_ami_from_instance.catalogue_ami.id
}


output "version" {
  value = var.app_version
}
