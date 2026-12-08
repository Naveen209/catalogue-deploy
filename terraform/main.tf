module "catalogue_instance" {
    source  = "terraform-aws-modules/ec2-instance/aws"
    ami = data.aws_ami.ami.id
    key_name = "DevOps_AWS"
    instance_type = "t3.micro"
    subnet_id = local.private_subnet_id
    vpc_security_group_ids = [data.aws_ssm_parameter.catalogue_sg.value]
    user_data = file("catalogue.sh")
    tags = merge(
    {
        Name = "${var.project_name}-catalogue-${var.Environment}"
    },var.common_tags
  )
  
}


resource "aws_route53_record" "catalogue" {
  zone_id = var.zone_id
  name    = "catalogue"
  type    = "A"
  ttl     = 300
  records = [module.catalogue_instance.private_ip]
}