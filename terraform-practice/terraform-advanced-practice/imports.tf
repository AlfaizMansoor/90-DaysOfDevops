# Import from AWS
import {
  id = "i-03641987faff06805"
  to = aws_instance.my_existing_instance
}

resource "aws_instance" "my_existing_instance" {
  ami           = "ami-0cef3c44c19f4cfec"
  instance_type = "t3.micro"
  key_name      = "new-key"
  tags = {
    Name = "test-server-import"
  }
}