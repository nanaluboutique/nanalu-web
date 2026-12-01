# Values Terraform prints after `apply` (and on `terraform output`), so we don't
# have to look them up in the console.

# Full address of the image storage, e.g.
# 123456789012.dkr.ecr.eu-north-1.amazonaws.com/nanalu-web — used to tag and
# push the image, and as the image name in the AWS Kubernetes overlay.
output "ecr_repository_url" {
  value = aws_ecr_repository.web.repository_url
}
