# The Kubernetes cluster (EKS), built with the community module
# terraform-aws-modules/eks. THIS is where the cost starts: ~$0.10/hour for the
# cluster itself + the machines below — destroy it at the end of each session.
module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 21.0"

  name = "nanalu"

  # 1.35, not EKS's default 1.37: kubectl (1.34, from Docker Desktop) must be at
  # most one version away from the cluster, and 1.35 is.
  kubernetes_version = "1.35"

  # Put the cluster in our network (network.tf), in the public slices.
  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.public_subnets

  # The cluster's API server (what kubectl talks to) is reachable from the
  # internet, so kubectl on the Mac can use it. Every request still needs a valid
  # AWS login — reachable is not the same as open.
  endpoint_public_access = true

  # Give whoever creates the cluster (our AccountFullAccessRole login) admin
  # rights inside Kubernetes, so kubectl works straight away.
  enable_cluster_creator_admin_permissions = true

  # Two module defaults we switch off, because the cluster is rebuilt every session:
  # - its own encryption key (KMS): AWS keeps a deleted key around for up to 30
  #   days, so each session would leave another one behind. EKS still encrypts
  #   Kubernetes Secrets by default with a key AWS manages.
  # - control-plane logs to CloudWatch: useful in production, but they cost per
  #   GB and we can read what we need with kubectl.
  create_kms_key              = false
  encryption_config           = null
  enabled_log_types           = []
  create_cloudwatch_log_group = false

  # The cluster's built-in helpers, run by AWS and kept up to date by it:
  #   vpc-cni    — gives every pod an address in our network (before machines start)
  #   kube-proxy — the Service "translation table" you know from Docker Desktop
  #   coredns    — the cluster's DNS (turns `postgres` into an address)
  addons = {
    vpc-cni = {
      before_compute = true
    }
    kube-proxy = {}
    coredns    = {}
  }

  # The machines pods run on: EC2 instances that AWS starts and replaces for us.
  eks_managed_node_groups = {
    default = {
      # ARM (Graviton) machines, matching the ARM image in ECR.
      ami_type       = "AL2023_ARM_64_STANDARD"
      instance_types = ["t4g.small"] # 2 CPUs, 2 GiB memory each

      # Always exactly two machines.
      min_size     = 2
      max_size     = 2
      desired_size = 2
    }
  }
}
