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
  default = "terra-security-group"
}

variable "s3_bucket" {
  type = string
  default  = "new-bucket"
}

variable env {
  type = string
  default = "dev"
}

variable ec2_ami_id {
  type = string
  default = "ami-0126975fb247bf2e7"
}

variable ec2_instance_type {
  type = string
  default = "t3.micro"
}

variable ec2_volume_size {
  type = number
  default = 10
}

variable ec2_instance_count {
  type = number
}