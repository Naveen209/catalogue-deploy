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


resource "aws_route53_record" "catalogue" {
  zone_id = var.zone_id
  name    = "${var.common_tags.component}-${var.common_tags.env}"
  type    = "A"
  ttl     = 300
  records = [module.catalogue_instance.private_ip]
}

output "version" {
  value = var.app_version
}
