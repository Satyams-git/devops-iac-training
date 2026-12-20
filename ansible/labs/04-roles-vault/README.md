# Lab 04-roles-vault – Roles, Vault and ansible-lint

Step-by-step guide: [`docs/04-roles-vault-lint.md`](../../docs/04-roles-vault-lint.md)

## Files

- `ansible.cfg`
- `cleanup.yml`
- `group_vars/workers/vars.yml`
- `group_vars/workers/vault.yml.example`
- `host_vars/worker1.yml`
- `host_vars/worker2.yml`
- `inventory.ini`
- `requirements.yml`
- `roles/app/defaults/main.yml`
- `roles/app/tasks/main.yml`
- `roles/common/defaults/main.yml`
- `roles/common/tasks/main.yml`
- `roles/common/templates/motd.j2`
- `roles/docker/defaults/main.yml`
- `roles/docker/tasks/main.yml`
- `site.yml`

## Before you run

`inventory.ini` with your IPs; Module 03 done (Docker on the workers is fine either way). The real `group_vars/workers/vault.yml` is created by you with `ansible-vault create` – it is never committed unencrypted, and the vault password file stays outside the repository.

## Run

```bash
ansible-vault create group_vars/workers/vault.yml   # vault_app_secret: "change-me-123"
ansible-playbook site.yml --ask-vault-pass
echo 'your-vault-password' > ~/.vault_pass && chmod 600 ~/.vault_pass
# ansible.cfg: uncomment vault_password_file
ansible-playbook site.yml                            # changed=0
ansible-lint --profile production site.yml roles/ cleanup.yml
```

## Expected result

Both apps running with `APP_ENV`/`APP_SECRET` from the vault; login banner on the workers; ansible-lint passes the production profile.

## Cleanup

```bash
ansible-playbook cleanup.yml
# then terminate the 3 instances, delete key pair ansible-key and security group ansible-sg
# (or terraform destroy in 00-lab-setup-terraform)
rm -f ~/.vault_pass
```
