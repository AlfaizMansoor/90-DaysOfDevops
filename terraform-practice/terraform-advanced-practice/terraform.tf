terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.70"
    }
  }

  # AWS remote backend
  backend "s3" {
    bucket       = "bucket-for-day-64"
    use_lockfile = true
    key          = "terraform.tfstate"
    region       = "ap-northeast-1"
  }
}