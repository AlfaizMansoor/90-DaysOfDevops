# resource block
resource aws_s3_bucket my_bucket {
  bucket = "${var.s3_bucket}-multienv-aws"
  tags = {
    Name = "${var.s3_bucket}-multienv-aws"
  }
}
