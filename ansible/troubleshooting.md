# Ansible Troubleshooting

Search this page for the text of your error.

## First steps for any problem

```bash
ansible --version                         # which ansible.cfg is used?
ansible-inventory --graph                 # is the host in the inventory?
ansible-inventory --host worker1          # which variables does it get?
ansible worker1 -m ping -vvvv             # full SSH debug
ssh -i ~/.ssh/ansible-key ubuntu@<ip>     # does plain SSH work?
ansible-playbook site.yml --syntax-check
ansible-playbook site.yml --check --diff
```

## SSH and connection

| Error | Cause | Fix |
|---|---|---|
| `UNREACHABLE! ... Permission denied (publickey)` | Wrong key or user | `ansible_user=ubuntu`, key path; test with plain `ssh -i` |
| `UNREACHABLE! ... Connection timed out` | Wrong IP, instance stopped, SG blocks 22 | Private IP; instance running; SG self-referencing SSH rule |
| `UNREACHABLE! ... Connection refused` | sshd not running / wrong port | Instance still booting? `ansible_port` |
| `WARNING: UNPROTECTED PRIVATE KEY FILE!` | Key permissions too open | `chmod 400` (Linux) / `icacls` (Windows) |
| `Host key verification failed` | IP reused by another server | `ssh-keygen -R <ip>` or `host_key_checking = False` (labs) |
| `/usr/bin/python3: not found` / `MODULE FAILURE` | No Python on the target | Install Python 3 (`raw` module), or use an image with Python |

## Inventory and config

| Error | Cause | Fix |
|---|---|---|
| `Could not match supplied host pattern` | Not in the project folder, or group typo | `cd` into the lab; `ansible --version`; `--graph` |
| `[WARNING]: provided hosts list is empty` | Inventory not found / empty | Check `inventory =` in `ansible.cfg` |
| `Ansible is being run in a world writable directory ... ignoring it as an ansible.cfg source` | Folder permissions 777 (shared folders, WSL `/mnt/c`) | `chmod 755` the folder, or `export ANSIBLE_CONFIG=$PWD/ansible.cfg` |
| Variables from `host_vars` not used | File name ≠ inventory alias, or wrong folder | `host_vars/worker1.yml` next to the playbook or inventory |

## YAML and playbook syntax

| Error | Cause | Fix |
|---|---|---|
| `Syntax Error while loading YAML` | Tabs or wrong indentation | `--syntax-check` shows the line; Vim `:set list` |
| `mapping values are not allowed here` | Missing space after `:` or a `:` inside an unquoted value | `key: value`; quote values with `:` |
| `found unacceptable key` / `did not find expected key` | Indentation off by one level | Align with the parent key |
| `We were unable to read either as JSON nor YAML ... "{{ ... }}"` | Value starts with `{{` without quotes | `dest: "{{ web_root }}/index.html"` |
| `conflicting action statements` | Two modules in one task | One module per task |
| `couldn't resolve module/action 'x'` | Typo or collection missing | `ansible-doc x`; `ansible-galaxy collection install` |

## Variables and templates

| Error | Cause | Fix |
|---|---|---|
| `'x' is undefined` | Not defined where you think / typo | `ansible-inventory --host`; `debug: var=x`; add a default |
| `Could not find or access 'x.j2'` | Wrong path | Playbook: `templates/` next to it; role: `roles/<r>/templates/` |
| `template error while templating string` | Jinja2 syntax (`{% endfor %}` missing, `}}` typo) | Fix the template line |
| Value is a string, not a list | Variable passed with `-e "x=a,b"` | Use JSON: `-e '{"x": ["a","b"]}'` |

## Privileges

| Error | Cause | Fix |
|---|---|---|
| `Missing sudo password` | `become` needs a password | Use a passwordless-sudo user, or `--ask-become-pass` |
| `Permission denied` / `Could not open lock file /var/lib/dpkg/lock` | Task needs root | `become: true` / `-b` |
| `Could not get lock /var/lib/dpkg/lock-frontend` | Another apt process (often unattended-upgrades on a new instance) | Wait 1–2 minutes and rerun |

## Handlers and idempotency

| Symptom | Cause | Fix |
|---|---|---|
| Handler did not run | Notifying task was `ok`; name mismatch; play failed before the end | Exact name; `--force-handlers`; `meta: flush_handlers` |
| Always `changed` | `command`/`shell` without `changed_when`, or a module recreating something | `changed_when`, `creates`; use a real module |
| `--check` fails on a new server | Later tasks depend on things only installed for real | Expected limitation; run normally once |

## Docker (Module 03/04)

| Error | Cause | Fix |
|---|---|---|
| `Cannot connect to the Docker daemon` | Service stopped | `ansible workers -m service -a "name=docker state=started" -b` |
| `permission denied ... docker.sock` | Group membership not active in this session | `-b` |
| `pull access denied` / `manifest unknown` | Image/tag wrong | Check Docker Hub |
| `port is already allocated` | Another container on that port | `docker ps`; remove it |
| `Error connecting: ... requests` | `python3-requests` missing | Install it on the worker |
| `toomanyrequests` | Docker Hub rate limit | Wait or `docker login` |

## Vault

| Error | Cause | Fix |
|---|---|---|
| `Attempting to decrypt but no vault secrets found` | No password given | `--ask-vault-pass` / `vault_password_file` |
| `Decryption failed` | Wrong password | Correct password; forgotten → recreate the file |
| `The vault password file ... was not found` | File path wrong | Create it; check `ansible.cfg` |
| Secret printed in output | Task without `no_log` | `no_log: true` |

## ansible-lint

| Rule | Meaning | Fix |
|---|---|---|
| `fqcn[action-core]` | Short module name | `ansible.builtin.apt` |
| `no-changed-when` | command/shell without `changed_when` | Add it, or use a module |
| `ignore-errors` | `ignore_errors: true` | `failed_when` with a condition |
| `name[casing]` | Task name starts lower-case | Capitalise |
| `risky-file-permissions` | File/template without `mode` | Add `mode: "0644"` |
| `yaml[truthy]` | `yes`/`no` | `true`/`false` |
| `var-naming[no-role-prefix]` | Role variable without role name prefix | Prefix (`docker_user`) |
