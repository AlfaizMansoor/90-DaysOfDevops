# AWS S3 Bucket
resource "aws_s3_bucket" "my_new_bucket" {
  bucket = "bucket-for-day-64"
}


# AWS Dynamodb Table
resource "aws_dynamodb_table" "remote-dynamodb-table" {
  name         = "TerraLearn-Table"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "LockID"

  attribute {
    name = "LockID"
    type = "S"
  }
}