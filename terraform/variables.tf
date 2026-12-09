variable "project_name" {
    default = "Roboshop"
}
variable "Environment" {
    default = "DEV"
}
variable "common_tags"{ 
    default = {
        terraform = true
        component = "catalogue"
        env = "devcd"
    }
}

variable "zone_id" {
  default = "Z037034227WXO956D2R9Q"
}

variable "ssh_user" {
  default = "ec2-user"
}

# variable "ssh_private_key" {
  
# }
variable "app_version" {
  default = "1.0.0"
}