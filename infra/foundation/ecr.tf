# The storage place for the nanalu app's image (ECR = Elastic Container
# Registry). EKS nodes download the image from here; they can't see images on
# a laptop. Lives in foundation/ so it survives destroying the cluster.
resource "aws_ecr_repository" "web" {
  name = "nanalu-web"

  # A tag (v1, v2, …) can only be pushed once and never overwritten, so `v1`
  # always means exactly the same image. Pushing a new version needs a new tag.
  image_tag_mutability = "IMMUTABLE"

  # Check each pushed image for known security problems (free basic scan).
  image_scanning_configuration {
    scan_on_push = true
  }
}

# Housekeeping: keep only the 10 most recent images and delete older ones
# automatically, so storage (and its cost) can't keep growing.
resource "aws_ecr_lifecycle_policy" "web" {
  repository = aws_ecr_repository.web.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep only the 10 most recent images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 10
      }
      action = { type = "expire" }
    }]
  })
}
