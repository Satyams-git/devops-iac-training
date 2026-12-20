# Lab 02-playbooks – Playbooks, templates, handlers, variables, facts

Step-by-step guide: [`docs/02-playbooks.md`](../../docs/02-playbooks.md)

## Files

- `ansible.cfg`
- `deploy_site.yml`
- `gather_info.yml`
- `install_nginx.yml`
- `install_packages.yml`
- `inventory.ini`
- `templates/index.html.j2`
- `templates/nginx-site.conf.j2`

## Before you run

`inventory.ini` with your IPs (copied from `01-basics`). Run commands **inside this folder** so `ansible.cfg` is used.

## Run

```bash
ansible workers -m ping
ansible-playbook install_nginx.yml          # run twice: changed=2, then changed=0
ansible-playbook deploy_site.yml --diff
ansible-playbook deploy_site.yml -e nginx_port=8085
ansible-playbook deploy_site.yml
ansible-playbook gather_info.yml
ansible-playbook install_packages.yml
```

## Expected result

nginx on both workers; each worker's page shows its own hostname, OS and IP at `http://<WORKER-PUBLIC-IP>`.

## Cleanup


Nothing required. (Module 03 reuses the workers; nginx on port 80 does not conflict with the app ports.)

