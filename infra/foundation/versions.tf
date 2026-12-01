# Long-lived, almost-free AWS resources for nanalu (#88): kept between sessions,
# unlike infra/cluster/ (VPC, EKS, RDS), which is created and destroyed each time.

# Which Terraform and which providers this folder needs. `terraform init` reads
# this and downloads the AWS provider (the plugin that talks to AWS's API).
terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

# How to reach AWS. Credentials come from the AWS CLI's login (`aws login`), the
# same way the `aws` command gets them; nothing secret is written here.
provider "aws" {
  # Our AWS project is limited to Stockholm.
  region = "eu-north-1"

  # Added to every resource this folder creates, so they're easy to find (and
  # to tell apart from anything else in the account) in the console and the bill.
  default_tags {
    tags = {
      Project   = "nanalu"
      ManagedBy = "terraform"
      Stack     = "foundation"
    }
  }
}
