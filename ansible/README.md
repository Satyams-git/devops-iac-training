# Ansible Training

Learn Ansible on a real 3-server lab on AWS: from the first `ping` to a role-based, vault-protected Docker deployment that passes `ansible-lint` in its strictest profile.

## The lab

```mermaid
flowchart LR
    L[Laptop] -- SSH --> M[Ansible-Master<br/>control node]
    M -- SSH --> W1[Ansible-Worker1]
    M -- SSH --> W2[Ansible-Worker2]
```

Three Ubuntu 24.04 EC2 instances (Free Tier type) in `ap-south-1`, built once in Module 00 and used until the end of Module 05. **Stop** them between sessions; terminate them at the end.

## Modules

| # | Module | Lab code | You will learn |
|---|---|---|---|
| 00 | [Lab setup](docs/00-lab-setup.md) | [labs/00-lab-setup-terraform](labs/00-lab-setup-terraform) (optional) | EC2 × 3, SSH keys, passwordless SSH, Ansible install (Console or Terraform) |
| 01 | [Ansible basics](docs/01-ansible-basics.md) | [labs/01-basics](labs/01-basics) | Architecture, agentless, idempotency, YAML, inventory, ad-hoc commands |
| 02 | [Playbooks](docs/02-playbooks.md) | [labs/02-playbooks](labs/02-playbooks) | Modules, templates, handlers, variables, facts, register, when, loops, ansible.cfg |
| 03 | [Docker deployment](docs/03-docker-deployment.md) | [labs/03-docker](labs/03-docker) | Docker basics, `command` vs `docker_container`, host_vars, real idempotency |
| 04 | [Roles, Vault, lint](docs/04-roles-vault-lint.md) | [labs/04-roles-vault](labs/04-roles-vault) | Roles, variable precedence, Jinja2, Ansible Vault, FQCN, ansible-lint |
| 05 | [Advanced playbooks](docs/05-advanced-playbooks.md) | [labs/05-advanced](labs/05-advanced) | block/rescue/always, include vs import, delegate_to, run_once, set_fact, lookups, custom facts, serial, async, Molecule, CI, AWX |

Then: the [capstone project](../capstone/README.md) – Terraform builds the infrastructure, Ansible configures it.

## Reference

- [Command cheat sheet](cheatsheet.md)
- [Troubleshooting](troubleshooting.md)

## How to use the labs

All commands run **on the Ansible-Master**:

```bash
git clone https://github.com/<YOUR-GITHUB-USER>/devops-iac-training.git
cd devops-iac-training/ansible/labs/01-basics
vim inventory.ini                     # your workers' private IPs
for d in ../02-playbooks ../03-docker ../04-roles-vault; do cp inventory.ini $d/; done
```

Each lab folder is a complete Ansible project (`ansible.cfg`, `inventory.ini`, playbooks). Always `cd` into the folder before running commands – that is how Ansible finds `ansible.cfg`.

Best way to learn: type each playbook yourself in Vim, run it, and only compare with the repository file when you are stuck.

## Never commit

- Private keys (`ansible-key`, `*.pem`)
- Vault password files (`~/.vault_pass`) – keep them outside the repository
- Unencrypted secrets. `vault.yml` may be committed **only** when encrypted (`head -1` shows `$ANSIBLE_VAULT;1.1;AES256`)

## Versions used

| Tool | Version |
|---|---|
| Ansible | `ansible` package from the official PPA (ansible-core 2.2x) |
| Collections | `community.docker` (included in the `ansible` package) |
| Managed nodes | Ubuntu 24.04 LTS |
| ansible-lint | latest via `pipx` |
