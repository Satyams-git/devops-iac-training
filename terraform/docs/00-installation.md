# Module 00 – Installation: AWS CLI, Terraform, kubectl

Set up your machine once, before any lab. You can work on **Windows** (PowerShell) or on a **Linux workstation** such as an Ubuntu EC2 instance. Every lab in this course runs in the AWS region **ap-south-1 (Mumbai)**.

**You will need:**

- An AWS account you are allowed to use for training
- Terraform **1.10 or newer** (needed for S3 native state locking in Module 08)
- AWS CLI v2
- kubectl (only for Module 10)
- Git and an editor (VS Code with the **HashiCorp Terraform** extension is recommended)

---

## 1. Install on Windows (winget)

`winget` is built into Windows 10 and 11. Open **PowerShell as Administrator** and run:

```powershell
winget install --id Amazon.AWSCLI -e
winget install --id Hashicorp.Terraform -e
winget install --id Kubernetes.kubectl -e
winget install --id Git.Git -e
```

Close PowerShell completely and open a new window so the updated `PATH` is loaded.

### Manual install (only if winget is blocked)

**AWS CLI (MSI):**

```powershell
Invoke-WebRequest "https://awscli.amazonaws.com/AWSCLIV2.msi" -OutFile "AWSCLIV2.msi"
msiexec.exe /i AWSCLIV2.msi /qn
```

**Terraform (ZIP):**

```powershell
# 1. Find the latest version number
(Invoke-WebRequest "https://checkpoint-api.hashicorp.com/v1/check/terraform" | ConvertFrom-Json).current_version

# 2. Download and extract (put the version from step 1 here)
$ver = "1.17.3"
Invoke-WebRequest "https://releases.hashicorp.com/terraform/$ver/terraform_${ver}_windows_amd64.zip" -OutFile "terraform.zip"
Expand-Archive terraform.zip -DestinationPath "C:\terraform" -Force

# 3. Add C:\terraform to the Machine PATH (safe way)
$machinePath = [Environment]::GetEnvironmentVariable("Path", "Machine")
[Environment]::SetEnvironmentVariable("Path", $machinePath + ";C:\terraform", "Machine")
```

> **Do not** use `setx PATH "$env:PATH;..."`. `setx` cuts PATH at 1024 characters, and `$env:PATH` mixes the Machine and User PATH, which creates duplicates.

**kubectl:** download `kubectl.exe` from <https://kubernetes.io/docs/tasks/tools/install-kubectl-windows/> and put it in `C:\terraform` (already on PATH).

---

## 2. Install on Linux (Ubuntu / Debian)

**Terraform** (official HashiCorp apt repository):

```bash
sudo apt-get update && sudo apt-get install -y gnupg software-properties-common wget unzip
wget -O- https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(. /etc/os-release && echo $VERSION_CODENAME) main" \
  | sudo tee /etc/apt/sources.list.d/hashicorp.list
sudo apt-get update && sudo apt-get install -y terraform
```

**AWS CLI v2:**

```bash
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o awscliv2.zip
unzip -q awscliv2.zip && sudo ./aws/install && rm -rf aws awscliv2.zip
```

**kubectl:**

```bash
sudo snap install kubectl --classic
```

---

## 3. Verify the tools

```bash
aws --version
terraform -version
kubectl version --client
git --version
```

Expected (your version numbers will be newer or equal):

```
aws-cli/2.x.x Python/3.x.x ...
Terraform v1.1x.x
Client Version: v1.3x.x
git version 2.x.x
```

If Terraform is older than 1.10, upgrade it (`winget upgrade Hashicorp.Terraform` or `sudo apt-get install --only-upgrade terraform`).

---

## 4. Create an IAM user and an access key

The AWS CLI and Terraform log in to AWS with an **access key**.

1. Open the AWS Console → **IAM** → **Users** → **Create user**.
2. Name it, for example `terraform-student`. Leave console access unticked if the user is only for the CLI.
3. Permissions: **Attach policies directly** → `AdministratorAccess` (training account only) → **Create user**.
4. Open the user → **Security credentials** tab → **Create access key** → use case **Command Line Interface (CLI)** → **Create access key**.
5. Copy the **Access key ID** and **Secret access key**, or download the `.csv`. You cannot see the secret again later.

> **Security rules**
> - Never share your keys, never paste them in chat, and never commit them to Git.
> - If a key is exposed, deactivate it in IAM immediately.
> - Delete the key when the course is over.
> - In a company, use IAM Identity Center (SSO) with `aws configure sso` and MFA instead of long-term keys.

---

## 5. Configure the AWS CLI

```bash
aws configure
```

```
AWS Access Key ID     : <your-access-key-id>
AWS Secret Access Key : <your-secret-access-key>
Default region name   : ap-south-1
Default output format : json
```

Check that it works:

```bash
aws sts get-caller-identity
```

You should see your account ID and your user ARN. The keys are stored in `~/.aws/credentials` (Linux) or `C:\Users\<you>\.aws\credentials` (Windows).

> Tip: long AWS CLI output opens in a pager. Run `export AWS_PAGER=""` (Linux) or `$env:AWS_PAGER=""` (PowerShell) to print it directly.

---

## 6. SSH key permissions on Windows

Several labs run `chmod 400 mykey` before SSH. `chmod` does not work in PowerShell; use this instead, inside the folder that holds the key:

```powershell
icacls mykey /inheritance:r
icacls mykey /grant:r "$($env:USERNAME):(R)"
ssh -i mykey ubuntu@<public-ip>
```

In Git Bash or WSL, `chmod 400 mykey` works normally.

---

## Checklist before the first lab

| Check | Command | Expected |
|---|---|---|
| AWS CLI | `aws --version` | `aws-cli/2.x` |
| AWS login | `aws sts get-caller-identity` | Your account ID and user ARN |
| Terraform | `terraform -version` | `v1.10` or newer |
| kubectl | `kubectl version --client` | `v1.3x` |
| Git | `git --version` | `git version 2.x` |

---

## Practice questions

1. Why does this course need Terraform 1.10 or newer?
2. Where does the AWS CLI store your access key on Linux? Why must that file never be committed to Git?
3. What does `aws sts get-caller-identity` prove?
4. Why is `setx PATH "$env:PATH;C:\terraform"` a bad idea on Windows?
5. What is a safer alternative to long-term access keys in a company?
