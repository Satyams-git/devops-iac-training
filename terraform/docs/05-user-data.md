# Module 05 – user_data: a Web Server That Configures Itself

**Goal:** run a shell script automatically when an EC2 instance boots for the first time, so the server installs Apache and serves a web page without anyone logging in.

**Lab code:** [`labs/05-user-data`](../labs/05-user-data) – Module 04 code plus `webscript.sh`.

```mermaid
sequenceDiagram
    participant TF as terraform apply
    participant AWS as EC2
    participant CI as cloud-init (on the server)
    TF->>AWS: RunInstances with user_data = webscript.sh
    AWS->>CI: First boot
    CI->>CI: apt-get install apache2
    CI->>CI: write /var/www/html/index.html
    Note over CI: 2-3 minutes after apply
    participant B as Browser
    B->>AWS: http://public-ip
    AWS-->>B: "We are learning Terraform"
```

---

## 1. Concept

`user_data` is a script that **cloud-init** runs **once, on the first boot** of an instance. It is typically used to install packages, write config files and start services.

You can write it inline in the resource, or keep it in a separate file. A separate file keeps the Terraform code clean, so this lab uses `webscript.sh`.

## 2. Step 1 – `webscript.sh`

```bash
#!/bin/bash
# user_data runs as the root user, so sudo is not needed.
apt-get update -y
apt-get install -y apache2
systemctl enable --now apache2

# Create HTML file
echo "<html><h1>We are learning Terraform</h1><p>Served by $(hostname)</p></html>" > /var/www/html/index.html
```

| Line | Meaning |
|---|---|
| `#!/bin/bash` | Required first line; tells cloud-init this is a bash script |
| `apt-get` | Ubuntu package manager (Amazon Linux uses `dnf`) |
| `systemctl enable --now apache2` | Start Apache now and on every reboot |
| `echo ... > /var/www/html/index.html` | Write the page into Apache's web root |

## 3. Step 2 – add `user_data` to the instance

```hcl
resource "aws_instance" "my_ec2" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  key_name               = aws_key_pair.my_key.key_name
  vpc_security_group_ids = [aws_security_group.ec2_sg.id]

  user_data = file("webscript.sh")

  # If the script changes, a new instance is created (otherwise the script does not run again)
  user_data_replace_on_change = true

  tags = {
    Name = "Terraform-WebServer"
  }
}

output "website_url" {
  description = "Open this URL in a browser (after 2-3 minutes)"
  value       = "http://${aws_instance.my_ec2.public_ip}"
}
```

`main.tf`, `variables.tf`, the key pair and the security group are the same as Module 04. Port 80 must be open in the security group.

## 4. Step 3 – apply and test

```bash
terraform init
terraform plan
terraform apply
```

```
Outputs:

ec2_public_ip = "13.233.xx.xx"
website_url   = "http://13.233.xx.xx"
```

> The page is **not** ready the moment apply finishes. The instance needs 2–3 minutes to boot and install Apache. Wait, then refresh. Use `http://`, not `https://`.

Open the `website_url` in a browser:

```
We are learning Terraform
Served by ip-172-31-xx-xx
```

### Troubleshooting on the server

```bash
ssh -i mykey ubuntu@<public-ip>
sudo cat /var/log/cloud-init-output.log   # full output of the user_data script
sudo systemctl status apache2             # is Apache running?
cat /var/www/html/index.html
```

---

## 5. What happens when you change the script?

`user_data` runs **only on the first boot**. If you edit `webscript.sh` and apply again:

- With `user_data_replace_on_change = true` (this lab): Terraform **destroys and recreates** the instance, so the new script runs. The plan shows `-/+ destroy and then create replacement`. The public IP changes.
- Without it: Terraform updates the user data in place (stop/start), but the script **does not run again**, so you do not see your change. This confuses many beginners.

> For anything more than a few setup commands, a configuration management tool such as **Ansible** is a better fit: it can re-apply changes to running servers without replacing them. See the Ansible part of this repository.

---

## 6. Summary

| Concept | Explanation |
|---|---|
| `user_data` | Script run by cloud-init on the first boot |
| `file("webscript.sh")` | Loads the script from a file |
| `user_data_replace_on_change` | Replaces the instance when the script changes |
| `/var/log/cloud-init-output.log` | Where to read the script's output and errors |

## Cleanup

```bash
terraform destroy
```

---

## Common errors

| Symptom | Cause | Fix |
|---|---|---|
| Browser: "This site can't be reached" right after apply | Script still running | Wait 2–3 minutes |
| Page never loads | Port 80 closed, or you used `https://` | Check the security group; use `http://` |
| Apache not installed | Script error | Read `/var/log/cloud-init-output.log` |
| Script edited but page unchanged | `user_data` only runs on first boot | Keep `user_data_replace_on_change = true` |
| `exec format error` / script ignored | Missing `#!/bin/bash` or Windows line endings (CRLF) | Add the shebang; save the file with LF line endings |

---

## Practice questions

1. When does `user_data` run, and as which user?
2. Where do you look if the web page does not appear?
3. What does `user_data_replace_on_change = true` change about the plan?
4. Why is `systemctl enable --now` better than `systemctl start`?
5. Why might a team use Ansible instead of a long `user_data` script?
6. What would you change in the script for an Amazon Linux 2023 AMI?
