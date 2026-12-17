# Outputs
output "public_ip" {
  value = aws_instance.my_existing_instance.public_ip
}

output "public_dns" {
  value = aws_instance.my_instance.public_dns
}

output "instance_id" {
  value = aws_instance.my_instance.id
}


# Outputs imported
output "public_ip_existing" {
  value = aws_instance.my_existing_instance.public_ip
}

output "public_dns_existing" {
  value = aws_instance.my_existing_instance.public_dns
}

output "instance_id_existing" {
  value = aws_instance.my_existing_instance.id
}