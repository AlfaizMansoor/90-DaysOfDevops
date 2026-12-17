variable "instances" {
  type = map(object({
    ami           = string
    user          = string
    os_family     = string
    instance_type = string
  }))

  default = {
    "control-node-ubuntu" = {
      ami           = "ami-03a23d9d58ea08615"
      os_family     = "Ubuntu26.04"
      user          = "ubuntu"
      instance_type = "t3.micro"
    }
    "worker-ubuntu" = {
      ami           = "ami-07f3a2cfd03d8ee81"
      os_family     = "Ubuntu24.04"
      user          = "ubuntu"
      instance_type = "t3.small"
    }
    "worker-redhat" = {
      ami           = "ami-0dfb1e7a5a62899ce"
      os_family     = "Redhat-10"
      user          = "ec2_user"
      instance_type = "t3.micro"
    }
    "worker-amazon" = {
      ami           = "ami-0e30f57315735eae4"
      os_family     = "Amazon-linux"
      user          = "ec2_user"
      instance_type = "t3.small"
    }
  }
}