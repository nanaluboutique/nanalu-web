# nanalu's own private network in AWS (a VPC), built with the community module
# terraform-aws-modules/vpc — it creates the ~20 pieces a working network needs.
# Networks themselves are free; the cost starts with what we put in them.
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.0"

  name = "nanalu"

  # The network's own address range: 10.0.x.x (65,536 addresses). Different from
  # the account's default network (172.31.x.x), so the two can't be confused.
  cidr = "10.0.0.0/16"

  # Two of Stockholm's data centres. EKS requires at least two, so the cluster
  # keeps working if one data centre has a problem.
  azs = ["eu-north-1a", "eu-north-1b"]

  # One public subnet (a slice of the network, 256 addresses) per data centre.
  # "Public" = connected to the internet. The cluster's machines go here, so
  # they can download images from ECR and Docker Hub.
  public_subnets = ["10.0.1.0/24", "10.0.2.0/24"]

  # Give machines started in the public subnets a public address automatically;
  # without one they can't reach the internet (we have no NAT Gateway, below).
  map_public_ip_on_launch = true

  # Database subnets: NOT connected to the internet. The Postgres database
  # (database.tf) lives here — reachable from inside the network only.
  database_subnets             = ["10.0.21.0/24", "10.0.22.0/24"]
  create_database_subnet_group = true

  # No NAT Gateway: it would let machines in private subnets reach the internet,
  # but costs ~$33/month. Learning shortcut — production puts the cluster's
  # machines in private subnets behind a NAT Gateway instead (see infra/README.md).
  enable_nat_gateway = false

  # Lets machines in the network use DNS names (needed by EKS).
  enable_dns_hostnames = true
  enable_dns_support   = true

  # Label the public subnets so Kubernetes knows where it may create internet-
  # facing load balancers (used when Traefik gets its public address in #91).
  public_subnet_tags = {
    "kubernetes.io/role/elb" = 1
  }
}
