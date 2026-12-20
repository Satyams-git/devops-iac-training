# Terraform Troubleshooting

All common errors from the labs in one place. Search this page for the text of your error.

## Setup and authentication

| Error | Cause | Fix |
|---|---|---|
| `No valid credential sources found` | AWS CLI not configured, or key expired | `aws sts get-caller-identity`; then `aws configure` |
| `UnauthorizedOperation` / `AccessDenied` / `not authorized to perform` | IAM user lacks a permission (or has a restrictive permission boundary) | Add the needed permissions to the user |
| `Unsupported argument "use_lockfile"` | Terraform older than 1.10 | Upgrade Terraform |
| `locked provider ... does not match configured version constraint` | Old `.terraform.lock.hcl` | `terraform init -upgrade` |
| `Required plugins are not installed` | `.terraform/` folder was deleted | `terraform init` |
| `Backend initialization required` / `Backend configuration changed` | Backend block added or changed | `terraform init -migrate-state` (keep state) or `-reconfigure` (fresh) |

## Code errors

| Error | Cause | Fix |
|---|---|---|
| `Reference to undeclared input variable` | `var.x` used without `variable "x"` | Declare it |
| `Invalid value for variable` | A `validation` rule failed | Pass an allowed value |
| `Duplicate resource "..." configuration` | Two files in one folder declare the same resource | One lab per folder; remove the duplicate |
| `Missing resource instance key` | Referred to a counted/for_each resource without `[0]` / `["key"]` | Add the index/key, or use `[*]` / a `for` expression |
| `The "count" and "for_each" meta-arguments are mutually-exclusive` | Both on one resource | Use one |
| `Invalid for_each argument ... known only after apply` | The map/set depends on values created during apply | Build it from variables or locals |
| `no file exists at "mykey.pub"` | Key not generated, wrong name or wrong folder | `ssh-keygen -t ed25519 -f mykey -N ""` in the lab folder |
| Strange characters / `Invalid character` | Smart quotes (`“ ”`) copied from a document | Use plain `"` |
| `Unsupported argument "cluster_name"` (EKS) | v20 examples with EKS module v21 | Use `name`, `kubernetes_version`, `addons`, `endpoint_public_access` |

## AWS resource errors

| Error | Cause | Fix |
|---|---|---|
| `BucketAlreadyExists` | Bucket name taken worldwide | Change `yourname` in the bucket name (and in the backend block) |
| `BucketAlreadyOwnedByYou` | Bucket exists in your account but not in this state | Import it, or delete it if it is an empty leftover |
| `BucketNotEmpty` on destroy | Objects or old versions remain | `force_destroy = true` in labs, or empty the bucket in the Console |
| `InvalidKeyPair.Duplicate` / `InvalidGroup.Duplicate` | Same name already exists (another lab, another workspace, or state lost) | Destroy the old lab; include the environment in names; never use `-reconfigure` when migrating |
| `AddressLimitExceeded` | All Elastic IPs used (default 5 per region) | Request a quota increase (Module 10) |
| `NodeCreationFailure: Instances failed to join the kubernetes cluster` | Usually no NAT → nodes cannot reach AWS/ECR | Fix NAT/EIP, then plan + apply again (failed node group is replaced) |
| `DependencyViolation` deleting a subnet/VPC | Something created outside Terraform still uses it (Kubernetes load balancer, manual ENI) | Delete that resource first, then destroy again |
| `Cannot import non-existent remote object` | Wrong ID, or the resource was terminated | Check with the AWS CLI |
| Import plan says `must be replaced` | Code does not match the real resource | Copy exact values; never apply it |

## State and locking

| Error | Cause | Fix |
|---|---|---|
| `Error acquiring the state lock` (someone else running) | Locking is working | Wait for the other run |
| `Error acquiring the state lock` (nobody running) | A run was interrupted (Ctrl+C, network, sleep) | `terraform force-unlock <LOCK_ID>` after confirming no one else is running |
| `S3 bucket "..." does not exist` | Backend bucket missing or name typo | Create it first; match names exactly |
| `Saved plan is stale` | State changed after `plan -out` | Run `terraform plan -out=plan.tfplan` again |
| `Resource precondition failed – Workspace and tfvars do not match` | Wrong workspace for the tfvars | `terraform workspace show`, select the right one |
| Terraform prompts `var.x – Enter a value:` | Required variable not set | Pass `-var-file` / `-var`; press Ctrl+C |

## Servers and networking

| Symptom | Cause | Fix |
|---|---|---|
| `UNPROTECTED PRIVATE KEY FILE` | Key permissions too open | `chmod 400 mykey` (Windows: `icacls`) |
| `Permission denied (publickey)` | Wrong user or key | `ssh -i mykey ubuntu@<ip>` |
| SSH `Connection timed out` | Port 22 closed, wrong IP, private subnet | Check security group, `terraform output`, subnet |
| Web page not loading | Script still running, port 80 closed, `https://` used | Wait 2–3 min; open port 80; use `http://` |
| Script output | – | `sudo cat /var/log/cloud-init-output.log` |
| `Package ... has no installation candidate` / `apt-get: command not found` | Script does not match the OS | Ubuntu → `apt-get`; Amazon Linux 2023 → `dnf` |

## Kubernetes / EKS

| Error | Cause | Fix |
|---|---|---|
| `dial tcp ...:443: i/o timeout` | Public endpoint off / IP not allowed | `endpoint_public_access = true`; check CIDRs; `aws eks update-kubeconfig` |
| `You must be logged in to the server` | kubectl uses a different IAM identity | `aws sts get-caller-identity`; add an access entry |
| Nodes `NotReady` | VPC CNI starting | Wait 3–5 min; check `aws-node` pods |
| `EXTERNAL-IP <pending>` | Missing `kubernetes.io/role/elb` tag on public subnets | Add the tag; `kubectl describe svc` |
| `curl: Could not resolve host` | New load balancer DNS not ready | Wait 1–3 min |

## Useful debugging commands

```bash
terraform validate
terraform plan -refresh-only
terraform state list
terraform state show <address>
TF_LOG=DEBUG TF_LOG_PATH=./tf-debug.log terraform plan
aws sts get-caller-identity
```
