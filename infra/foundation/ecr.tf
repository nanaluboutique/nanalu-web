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

# Housekeeping, so storage (and its cost) can't keep growing.
#
# Each `docker push` from Docker Desktop creates THREE entries: the tagged
# "table of contents" (image index, e.g. v1) plus two untagged ones it points to
# (the image itself and a small build record). So we count TAGGED versions only;
# counting every entry would keep just ~3 real versions instead of 10.
resource "aws_ecr_lifecycle_policy" "web" {
  repository = aws_ecr_repository.web.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Keep the 10 most recent tagged versions (v1, v2, ...)"
        selection = {
          tagStatus      = "tagged"
          tagPatternList = ["v*"]
          countType      = "imageCountMoreThan"
          countNumber    = 10
        }
        action = { type = "expire" }
      },
      {
        # Leftovers only: ECR won't expire an untagged entry while a tagged
        # version still points to it, so this just clears what's left behind
        # after rule 1 removes an old version.
        rulePriority = 2
        description  = "Remove untagged leftovers after 1 day"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = 1
        }
        action = { type = "expire" }
      },
    ]
  })
}
