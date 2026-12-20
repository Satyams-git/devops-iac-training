# Module 00 – Lab Setup: 3 EC2 Instances, SSH Keys and Ansible

**Goal:** build the lab used in every Ansible module: one **control node** (Ansible-Master) and two **managed nodes** (Ansible-Worker1, Ansible-Worker2) on AWS, passwordless SSH from master to workers, and Ansible installed on the master.

**Two ways to build it:**

- **Option A – AWS Console** (below): best the first time, you see every piece.
- **Option B – Terraform:** [`labs/00-lab-setup-terraform`](../labs/00-lab-setup-terraform) builds the same thing and generates the inventory (see [Option B](#option-b--build-the-lab-with-terraform)).

> 💰 3 × t3.micro. Free Tier covers 750 instance-hours per month in total, so 3 instances use it up 3× faster. **Stop** the instances between sessions (don't terminate – you need them until Module 04), and terminate them at the end.

```mermaid
flowchart LR
    L[Your laptop] -- "SSH (public IP)" --> M[Ansible-Master<br/>control node<br/>Ansible installed]
    M -- "SSH (private IP)" --> W1[Ansible-Worker1<br/>managed node]
    M -- "SSH (private IP)" --> W2[Ansible-Worker2<br/>managed node]
    B[Browser] -- "HTTP 80 / 8081-8085" --> W1 & W2
```

| Machine | Role | Name |
|---|---|---|
| Your laptop | Only used to SSH into the master | – |
| EC2 #1 | Control node (Ansible runs here) | Ansible-Master |
| EC2 #2 | Managed node | Ansible-Worker1 |
| EC2 #3 | Managed node | Ansible-Worker2 |

**Prerequisites:** AWS account with a billing alert, region **Asia Pacific (Mumbai) ap-south-1**, a terminal (Windows PowerShell, macOS/Linux terminal).

---

## Option A – Build the lab in the AWS Console

### Step 1 – Create an SSH key (laptop)

An SSH key is a pair: the **private key** stays with you, the **public key** goes on servers.

```powershell
cd $HOME
mkdir ansible-lab
cd ansible-lab
ssh-keygen -t rsa -b 4096 -f ansible-key -C "ansible-lab"
```

| Part | Meaning |
|---|---|
| `-t rsa -b 4096` | RSA key, 4096 bits |
| `-f ansible-key` | Creates `ansible-key` (private) and `ansible-key.pub` (public) |
| `-C "ansible-lab"` | Comment – otherwise your user/PC name is written into the public key |

Press **Enter** twice (empty passphrase, lab only).

**Windows only – fix the key permissions** (otherwise SSH refuses it with `UNPROTECTED PRIVATE KEY FILE`):

```powershell
icacls .\ansible-key /inheritance:r
icacls .\ansible-key /grant:r "$($env:USERNAME):(R)"
```

On macOS/Linux: `chmod 400 ansible-key`.

### Step 2 – Import the public key into AWS

EC2 → **Network & Security → Key Pairs → Actions → Import key pair** → Name `ansible-key` → paste the content of `ansible-key.pub` → **Import key pair**.

### Step 3 – Security group

EC2 → **Security Groups → Create security group** → Name `ansible-sg`, VPC default. Inbound rules:

| Type | Port | Source | Why |
|---|---|---|---|
| SSH | 22 | My IP (or 0.0.0.0/0 for the lab) | Laptop → master |
| SSH | 22 | `ansible-sg` (the group itself) | Master → workers |
| HTTP | 80 | 0.0.0.0/0 | Module 02 – nginx website |
| Custom TCP | 8081-8085 | 0.0.0.0/0 | Modules 03/04 – Docker apps |

The second rule uses the security group as the **source**: every instance in `ansible-sg` may SSH to every other one. (Create the group first, then edit it to add this rule.)

### Step 4 – Launch 3 instances at once

EC2 → **Launch instances**:

1. Name: `Ansible-Node` (renamed later)
2. AMI: **Ubuntu Server 24.04 LTS**, 64-bit (x86)
3. Instance type: a **Free tier eligible** one (`t3.micro` or `t2.micro`)
4. Key pair: `ansible-key`
5. Network settings → **Select existing security group** → `ansible-sg`
6. Summary (right side) → **Number of instances: 3** → **Launch instance**

Rename them (pencil icon): `Ansible-Master`, `Ansible-Worker1`, `Ansible-Worker2`. Note the IPs:

```
Ansible-Master   Public IP: ______________
Ansible-Worker1  Public IP: ______________  Private IP: ______________
Ansible-Worker2  Public IP: ______________  Private IP: ______________
```

**Public IP** = from your laptop/browser. **Private IP** = from the master to the workers (inside the VPC). The private IP survives stop/start, so the inventory uses private IPs.

### Step 5 – SSH from the laptop to the master

```powershell
ssh -i .\ansible-key ubuntu@<MASTER-PUBLIC-IP>
```

`ubuntu` is the default user of Ubuntu AMIs. Answer `yes` to the host-key question. The prompt changes to `ubuntu@ip-172-31-x-x:~$`.

### Step 6 – Copy the private key to the master

The master needs the private key to log in to the workers. Exit the master (`exit`) and run **on the laptop**:

```powershell
scp -i .\ansible-key .\ansible-key ubuntu@<MASTER-PUBLIC-IP>:/home/ubuntu/
```

Then on the master:

```bash
ssh -i .\ansible-key ubuntu@<MASTER-PUBLIC-IP>     # from the laptop
mv ~/ansible-key ~/.ssh/
chmod 400 ~/.ssh/ansible-key
ls -la ~/.ssh/
```

You see `-r-------- ... ansible-key` and `authorized_keys`. AWS already put `ansible-key.pub` into `authorized_keys` on **all three** instances – that is why you could log in.

> In a real company you would not copy a personal private key to a server. You would create a dedicated key on the control node, or use SSH agent forwarding / AWS SSM. For the lab, copying is the simplest way.

### Step 7 – Test master → worker SSH

```bash
ssh -i ~/.ssh/ansible-key ubuntu@<WORKER1-PRIVATE-IP>
sudo hostnamectl set-hostname ansible-worker-1
exit
ssh -i ~/.ssh/ansible-key ubuntu@<WORKER2-PRIVATE-IP>
sudo hostnamectl set-hostname ansible-worker-2
exit
```

No password was asked – this is **passwordless SSH**, exactly what Ansible uses.

> **When do you need `ssh-copy-id`?** Only when the workers were created with a different key. `ssh-copy-id -i ~/.ssh/ansible-key.pub ubuntu@<WORKER-IP>` adds a public key to the worker's `authorized_keys`. In this lab it reports "All keys were skipped because they already exist".

### Step 8 – Install Ansible on the master (official PPA)

Ubuntu's own repository has an older Ansible. Use the official PPA:

```bash
sudo apt update
sudo apt install -y software-properties-common
sudo add-apt-repository --yes --update ppa:ansible/ansible
sudo apt install -y ansible git tree
ansible --version
```

Expected (version numbers can differ):

```
ansible [core 2.2x.x]
  config file = None
  python version = 3.12.x
```

The `ansible` package includes `ansible-core` **plus** the common collections (e.g. `community.docker`, `amazon.aws`).

### Step 9 – Get the lab files on the master

```bash
cd ~
git clone https://github.com/<YOUR-GITHUB-USER>/devops-iac-training.git
cd devops-iac-training/ansible/labs
ls
```

Each lab folder has its own `inventory.ini` with placeholders. Edit it once (Module 01) and copy it to the other lab folders.

> **Learning tip:** type the playbooks yourself in Vim first; use the repository files to compare when you are stuck.

---

## Option B – Build the lab with Terraform

If you have done the Terraform modules, build the same lab in 2 minutes:

```bash
# on your laptop, after Step 1 (SSH key) above
cd ansible/labs/00-lab-setup-terraform
cp terraform.tfvars.example terraform.tfvars
# edit public_key_path (use / even on Windows)
terraform init
terraform apply
terraform output
```

Terraform creates the key pair, the security group (including the self-referencing SSH rule), the 3 instances and the file **`inventory.generated.ini`** with the workers' private IPs. Continue with Step 5 above (SSH to the master), copy the key (Step 6), install Ansible (Step 8), then copy the generated inventory to the master:

```powershell
scp -i ansible-key inventory.generated.ini ubuntu@<MASTER-PUBLIC-IP>:/home/ubuntu/inventory.ini
```

**Cleanup at the end of the course:** `terraform destroy` in the same folder.

---

## Stop / start between sessions

- **Stop** (not terminate) the 3 instances when you are done for the day.
- After **start**, the **public** IPs change (use the new master IP for SSH; use the new worker public IPs in the browser). The **private** IPs stay the same – the inventory does not change.

## Common errors

| Error | Cause | Fix |
|---|---|---|
| `WARNING: UNPROTECTED PRIVATE KEY FILE!` (Windows) | Key readable by other users | `icacls` commands in Step 1 |
| `WARNING: UNPROTECTED PRIVATE KEY FILE!` (master) | Missing `chmod 400` | `chmod 400 ~/.ssh/ansible-key` |
| `Permission denied (publickey)` | Wrong key path or user | `-i` path; user is `ubuntu` |
| `Connection timed out` | Port 22 closed / wrong IP | Check `ansible-sg`; master → worker needs the private IP and the self-referencing rule |
| `Host key verification failed` | A different server used this IP before | `ssh-keygen -R <ip>` |
| `add-apt-repository: command not found` | Missing package | `sudo apt install -y software-properties-common` |
| `ansible: command not found` | Install failed | Repeat Step 8, read the apt error |

## Checklist

- [ ] 3 instances running: Ansible-Master, Ansible-Worker1, Ansible-Worker2
- [ ] Laptop → master SSH works
- [ ] Key on the master at `~/.ssh/ansible-key`, permission 400
- [ ] Master → both workers SSH works without a password
- [ ] `ansible --version` works on the master
- [ ] Repository cloned on the master
