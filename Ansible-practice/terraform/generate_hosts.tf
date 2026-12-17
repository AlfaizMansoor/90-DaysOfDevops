resource "local_file" "host_file" {
  filename = "hosts"
  content = {
    for name, instance in aws_instance.myintance : name => {
      public_ip = instance.public_ip
      user = var.instances[name].user
    }
  }
}