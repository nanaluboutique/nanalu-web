# infra/ — nanalu on AWS with Terraform

Terraform code that builds nanalu's AWS resources. You describe what should exist
in the `.tf` files; Terraform builds it, and can remove it again with one command.

**Railway is unaffected** — it only uses the `Dockerfile` and `railway.json`. This
folder is a learning setup (EKS, issues #88–#91), not production.

## What's here

| Folder        | What it builds                                                   | Lifetime                       | Cost                          |
| ------------- | ---------------------------------------------------------------- | ------------------------------ | ----------------------------- |
| `foundation/` | ECR repository `nanalu-web` (image storage) + a $10 budget alert | stays up between sessions      | a few cents a month           |
| `cluster/`    | VPC, EKS cluster (2 ARM nodes), RDS Postgres                     | build and destroy each session | ~$0.15–0.20 per hour while up |

Each folder is a **separate Terraform project**: its own setup (`versions.tf`),
its own state, its own `terraform init`. Destroying `cluster/` can never touch
the images in `foundation/`.

The AWS account is limited to **`eu-north-1` (Stockholm)** and has a project
spend limit of $50/month (a hard stop; raised from $20 because its early controls
can block creating a cluster at $20). The budget in `foundation/` is the early
warning before that.

## One-time setup

```bash
brew install awscli
brew install hashicorp/tap/terraform
aws configure set region eu-north-1
aws login                      # opens the browser; pick the "Ctrl Shift Create" sign-in
aws sts get-caller-identity    # should show assumed-role/AccountFullAccessRole/…
```

`aws login` gives the CLI temporary credentials from your console sign-in and
renews them automatically. Terraform uses the same login — **no keys or passwords
go in any file here.** If a command says the credentials expired, run `aws login`
again.

Then, in `foundation/`, add your private values (the file is gitignored):

```bash
cd infra/foundation
cp terraform.tfvars.example terraform.tfvars   # then put your email in it
terraform init                                 # downloads the AWS provider into .terraform/
```

## Everyday workflow

Run these inside the folder you're working on (e.g. `infra/foundation`):

| Command                | What it does                                                                    | Touches AWS?     |
| ---------------------- | ------------------------------------------------------------------------------- | ---------------- |
| `terraform fmt`        | Tidies the layout of the `.tf` files (`-check` only checks)                     | no               |
| `terraform validate`   | Checks the code makes sense (names, required settings, links between resources) | no               |
| `terraform plan`       | Shows what it **would** create / change / destroy                               | reads only       |
| `terraform apply`      | Shows the plan, asks for `yes`, then builds it                                  | **yes**          |
| `terraform output`     | Prints the outputs again (e.g. `ecr_repository_url`)                            | no (reads state) |
| `terraform state list` | Lists what Terraform built                                                      | no (reads state) |
| `terraform destroy`    | Shows what it would remove, asks for `yes`, then removes it                     | **yes**          |

Always read the plan before typing `yes` — especially any line that says
**destroy** or **replace**.

## Pushing the app image to ECR

```bash
REPO=$(terraform -chdir=infra/foundation output -raw ecr_repository_url)

aws ecr get-login-password | docker login --username AWS --password-stdin "${REPO%%/*}"
docker build --platform linux/arm64 -t nanalu-web:<local-tag> .
docker tag nanalu-web:<local-tag> "$REPO":<new-tag>
docker push "$REPO":<new-tag>
```

- **Tags can't be reused** — the repository is `IMMUTABLE`, so every push needs a
  new tag (`v2`, `v3`, …). Pushing a different image to an existing tag is refused.
- **Always build for ARM** (`--platform linux/arm64`), to match the Graviton
  (`t4g`) nodes planned for the cluster. An Apple Silicon Mac builds ARM anyway,
  but an Intel machine or CI wouldn't — and an x86 image crashes on ARM nodes
  with `exec format error`.
- Only the **10 newest tagged versions** (`v*`) are kept (lifecycle policy);
  older ones are deleted automatically, and their untagged leftovers a day later.
- Each push is **scanned for known vulnerabilities** (results in the ECR console).

## The cluster: one session, start to finish

Everything in `cluster/` costs money while it exists, so a session always ends
with `destroy`. Allow about an hour: ~20 min to build, ~15 min to destroy.

### What it builds

- **`network.tf`** — a VPC `10.0.0.0/16` (community module `terraform-aws-modules/vpc`)
  in two data centres (`eu-north-1a`, `1b`):
  - 2 **public subnets** (`10.0.1.0/24`, `10.0.2.0/24`): their route table sends
    `0.0.0.0/0` to the internet gateway, and machines get a public address. The
    nodes live here. Tagged `kubernetes.io/role/elb` for load balancers (#91).
  - 2 **database subnets** (`10.0.21.0/24`, `10.0.22.0/24`): only the main route
    table (`10.0.0.0/16 → local`), so no road to the internet.
  - **No NAT Gateway** (~$33/month): a learning shortcut. Production would put the
    nodes in private subnets and give them internet access through a NAT Gateway.
- **`eks.tf`** — EKS **1.35** (community module `terraform-aws-modules/eks`), 1.35
  because kubectl (1.34, from Docker Desktop) must be within one version. Managed
  node group of **2 × `t4g.small`** (ARM). Add-ons: vpc-cni, kube-proxy, coredns.
  The module's own KMS key and CloudWatch logs are switched off (each session
  would otherwise leave a key behind / pay for logs).
- **`database.tf`** — **RDS Postgres 17** (AWS's current 17.x) on `db.t4g.micro`, encrypted at rest, in the database
  subnets, `publicly_accessible = false`, no backups, no final snapshot (rebuilt
  every session — the opposite of what real data needs). Its security group allows
  **only port 5432 from the nodes' security group**, so pods on the cluster can
  connect and nothing else can. Password from `random_password` (it lives in the
  state file).

### Build

Before the first build of a month, check the spend limit's early controls (above).

```bash
cd infra/cluster
terraform init          # first time, or after adding a module/provider
terraform apply         # expect ~49 to add; ~20 min
aws eks update-kubeconfig --region eu-north-1 --name nanalu --alias nanalu-eks
kubectl get nodes       # 2 nodes, Ready, with 10.0.1.x / 10.0.2.x addresses
```

`update-kubeconfig` adds the `nanalu-eks` context **and switches kubectl to it**.
kubectl then logs in with `aws eks get-token` (your `aws login` session) — if
`aws login` expires, kubectl on EKS stops working until you log in again.

### Check the database is reachable from the cluster only

From a pod on EKS (should print `PostgreSQL 17.x …`):

```bash
kubectl run psql-test --rm -it --restart=Never --image=postgres:17-alpine \
  --env="DATABASE_URL=$(terraform output -raw database_url)" \
  -- sh -c 'psql "${DATABASE_URL%%\?*}" -c "select version();"'
```

From the Mac (should time out — the name resolves to a private `10.0.2x.x` address):

```bash
nc -vz -G 5 "$(terraform output -raw db_address)" 5432
```

`database_url` contains the password and is marked `sensitive`: only print it on
purpose, and never paste it anywhere. Note the psql test passes it as a plain
environment variable, so while the test pod exists the password is readable in
its spec (`kubectl get pod psql-test -o yaml`). Acceptable here — the pod is
deleted straight away (`--rm`) and the password is new every session — but an
app uses a Kubernetes Secret instead (#91).

**Security notes for this learning setup:** the cluster's API endpoint is public
(any address can reach it, but every request needs a valid AWS login); in
production you'd restrict it with `endpoint_public_access_cidrs` or make it
private. The database is encrypted at rest and private.

### Destroy (every session)

```bash
kubectl config use-context docker-desktop   # switch back BEFORE deleting the context
kubectl config delete-context nanalu-eks
terraform destroy                           # expect ~49 to destroy; ~15 min
```

Then check nothing is left (ask each service directly — the tag search lags behind
and can still list just-deleted resources for a while):

```bash
terraform state list                                   # empty
aws eks list-clusters                                  # []
aws rds describe-db-instances --query 'DBInstances'    # []
aws ec2 describe-instances --filters Name=instance-state-name,Values=pending,running,stopping,stopped --query 'Reservations'   # []
aws elbv2 describe-load-balancers --query 'LoadBalancers'                                                                     # []
```

Once Kubernetes creates load balancers (#91), delete those Services/Ingresses
**before** `terraform destroy`: Terraform doesn't know about them, they keep the
VPC in use, and the destroy gets stuck while they keep costing money.

## Rules

- **Never commit state** (`terraform.tfstate*`) — it's Terraform's record of what
  it built and can contain secrets (`cluster/`'s state holds the database
  password). It lives only on this Mac for now; teams keep it in S3 with locking.
- **Never commit `terraform.tfvars`** — private values (the alert email). Commit
  `terraform.tfvars.example` instead, with placeholders.
- **Do commit `.terraform.lock.hcl`** — it pins the exact provider version, like
  `package-lock.json`.
- `.terraform/` is the downloaded provider — never committed, re-created by
  `terraform init`.
- **Destroying `foundation/`** fails while the ECR repository still holds images
  (on purpose, so images aren't deleted by accident). Delete the images first if
  you really mean it.
