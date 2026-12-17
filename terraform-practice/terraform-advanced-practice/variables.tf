# variables
variable "ec2_instance_name" {
  type        = string
  default     = "my-new-server"
  description = "This variable holds ec2 instance name"
}


variable "ec2_volume_state" {
  type        = string
  default     = "stopped"
  description = "This variable holds EC2 instance state"
}

variable "ec2_security_group" {
  type    = string
  default = "terraform-security-group-advanced-day-62"
}