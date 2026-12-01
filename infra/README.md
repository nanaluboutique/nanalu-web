# infra/ — nanalu on AWS with Terraform

Terraform code that builds nanalu's AWS resources. You describe what should exist
in the `.tf` files; Terraform builds it, and can remove it again with one command.

**Railway is unaffected** — it only uses the `Dockerfile` and `railway.json`. This
folder is a learning setup (EKS, issues #88–#91), not production.

## What's here

| Folder        | What it builds                                                   | Lifetime                       | Cost                          |
| ------------- | ---------------------------------------------------------------- | ------------------------------ | ----------------------------- |
| `foundation/` | ECR repository `nanalu-web` (image storage) + a $10 budget alert | stays up between sessions      | a few cents a month           |
| `cluster/`    | VPC, EKS cluster, RDS Postgres (#89, not built yet)              | build and destroy each session | ~$0.25–0.30 per hour while up |

Each folder is a **separate Terraform project**: its own setup (`versions.tf`),
its own state, its own `terraform init`. Destroying `cluster/` can never touch
the images in `foundation/`.

The AWS account is limited to **`eu-north-1` (Stockholm)** and has a project
spend limit of $20/month (a hard stop). The budget in `foundation/` is the early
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

## Rules

- **Never commit state** (`terraform.tfstate*`) — it's Terraform's record of what
  it built and can contain secrets (e.g. the database password, once `cluster/`
  exists). It lives only on this Mac for now; teams keep it in S3 with locking.
- **Never commit `terraform.tfvars`** — private values (the alert email). Commit
  `terraform.tfvars.example` instead, with placeholders.
- **Do commit `.terraform.lock.hcl`** — it pins the exact provider version, like
  `package-lock.json`.
- `.terraform/` is the downloaded provider — never committed, re-created by
  `terraform init`.
- **Destroying `foundation/`** fails while the ECR repository still holds images
  (on purpose, so images aren't deleted by accident). Delete the images first if
  you really mean it.
