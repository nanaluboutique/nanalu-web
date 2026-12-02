# The paid part of nanalu's AWS setup (#89): network, EKS cluster, database.
# Built at the start of a session and destroyed at the end (≈ $0.15–0.20/hour
# while it exists). A separate project from infra/foundation/, so destroying
# this can never touch the images in ECR.

terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    # Generates the database password (database.tf).
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

provider "aws" {
  # Our AWS project is limited to Stockholm.
  region = "eu-north-1"

  # Same name tags as foundation/, except Stack, so the bill shows which part
  # of the setup a cost came from. Modules used in this folder get these too.
  default_tags {
    tags = {
      Project   = "nanalu"
      ManagedBy = "terraform"
      Stack     = "cluster"
    }
  }
}
