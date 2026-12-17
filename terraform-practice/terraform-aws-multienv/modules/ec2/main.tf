

# key value pair
resource "aws_key_pair" "my_key_pair" {

  key_name   = "${var.env}-new-key"
  public_key = file("././new-key.pub")

}

# VPC default
resource "aws_default_vpc" "default" {
}

# Security Group
resource "aws_security_group" "my_security_group" {

  name        = "${var.env}-terra-security-group"
  vpc_id      = aws_default_vpc.default.id
  description = "This id inbound and outbound rules for security group"
}

# Inbound and Outbound port rules
resource "aws_vpc_security_group_ingress_rule" "allow_port" {

  security_group_id = aws_security_group.my_security_group.id
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 80
  ip_protocol       = "tcp"
  to_port           = 80
}

resource "aws_vpc_security_group_ingress_rule" "allow_ssh" {

  security_group_id = aws_security_group.my_security_group.id
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 22
  ip_protocol       = "tcp"
  to_port           = 22
}

resource "aws_vpc_security_group_egress_rule" "allow_traffic" {

  security_group_id = aws_security_group.my_security_group.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1" # means all ports exist
}

# EC2 Instance
resource "aws_instance" "my_instance" {
  count     = var.ec2_instance_count

  ami           = var.ec2_ami_id
  instance_type = var.ec2_instance_type
  key_name      = aws_key_pair.my_key_pair.key_name
  vpc_security_group_ids = [aws_security_group.my_security_group.id]
  
  tags = {
    Name = "${var.env}-${var.ec2_instance_name}"
  }

  root_block_device {
    volume_size = var.ec2_volume_size
    volume_type = "gp3"
  }
}


# AWS Instance State
resource "aws_ec2_instance_state" "my_state" {
  count     = var.ec2_instance_count


  instance_id = aws_instance.my_instance[count.index].id
  state       = var.ec2_volume_state
}
