# Printed after `apply` (and on `terraform output`).

# The region the provider uses (versions.tf), so it's written in one place only.
data "aws_region" "current" {}

output "cluster_name" {
  value = module.eks.cluster_name
}

# The command that adds this cluster to ~/.kube/config, so kubectl can use it.
output "configure_kubectl" {
  value = "aws eks update-kubeconfig --region ${data.aws_region.current.region} --name ${module.eks.cluster_name} --alias nanalu-eks"
}

# The database's address inside the network (not reachable from the internet).
output "db_address" {
  value = aws_db_instance.nanalu.address
}

# The app's DATABASE_URL for EKS (#91). `sensitive` hides it in plan/apply
# output; show it on purpose with: terraform output -raw database_url
output "database_url" {
  value     = "postgresql://${aws_db_instance.nanalu.username}:${random_password.db.result}@${aws_db_instance.nanalu.address}:5432/${aws_db_instance.nanalu.db_name}?schema=public"
  sensitive = true
}
