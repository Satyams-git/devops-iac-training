# Ansible Cheat Sheet

## Inventory and ad-hoc

```bash
ansible-inventory --graph                     # groups and hosts
ansible-inventory --host worker1              # all variables of one host
ansible-inventory --list -y                   # whole inventory as YAML
ansible all --list-hosts

ansible workers -m ping
ansible workers -a "uptime"                   # command module (default)
ansible workers -m shell -a "ps aux | head"   # pipes need shell
ansible workers -m apt -a "name=tree state=present update_cache=true" -b
ansible workers -m service -a "name=nginx state=restarted" -b
ansible workers -m copy -a "src=./a.txt dest=/tmp/a.txt"
ansible workers -m fetch -a "src=/etc/hostname dest=/tmp/fetched/"
ansible workers -m setup -a "filter=ansible_distribution*"
ansible worker1 -a "docker ps" -b
```

| Flag | Meaning |
|---|---|
| `-i inventory.ini` | Inventory (not needed with `ansible.cfg`) |
| `-m module` / `-a "args"` | Module / its arguments |
| `-b` | become (sudo) |
| `-u user` / `--private-key key` | SSH user / key |
| `-f 20` | Forks: hosts in parallel (default 5) |

## Playbooks

```bash
ansible-playbook site.yml
ansible-playbook site.yml --syntax-check
ansible-playbook site.yml --check --diff        # dry run with file diffs
ansible-playbook site.yml --limit worker1
ansible-playbook site.yml --tags deploy
ansible-playbook site.yml --skip-tags slow
ansible-playbook site.yml -e "nginx_port=8085"
ansible-playbook site.yml -e @extra.yml
ansible-playbook site.yml --list-tasks --list-tags --list-hosts
ansible-playbook site.yml --start-at-task "Install nginx"
ansible-playbook site.yml --step
ansible-playbook site.yml -vvv
```

## Playbook skeleton

```yaml
---
- name: Play name
  hosts: workers
  become: true
  gather_facts: true
  serial: 1                     # rolling: one host at a time
  vars:
    port: 80
  pre_tasks: []
  roles:
    - common
  tasks:
    - name: Task name
      ansible.builtin.apt:
        name: nginx
        state: present
      notify: Reload nginx
      tags: [packages]
      when: ansible_facts['os_family'] == "Debian"
      register: result
      changed_when: false
      failed_when: result.rc not in [0, 1]
      loop: "{{ list }}"
      no_log: true
  handlers:
    - name: Reload nginx
      ansible.builtin.service:
        name: nginx
        state: reloaded
```

## Variables – precedence (low → high)

role `defaults` → inventory `group_vars/all` → `group_vars/<group>` → `host_vars/<host>` → facts → play `vars` / `vars_files` → role `vars` → `set_fact` / `register` → `-e` extra vars

## Useful magic variables and facts

| Variable | Value |
|---|---|
| `inventory_hostname` | Inventory alias (`worker1`) |
| `ansible_host` | Address used to connect |
| `groups['workers']` | List of hosts in a group |
| `hostvars['worker1']` | All variables of another host |
| `play_hosts` / `ansible_play_hosts` | Hosts in the current play |
| `ansible_facts['default_ipv4']['address']` | Primary IP |
| `ansible_facts['distribution']`, `['os_family']` | Ubuntu / Debian |

## Jinja2

```jinja
{{ var }}  {{ var | default('x') }}  {{ name | upper }}  {{ list | join(', ') }}
{{ list | length }}  {{ dict | dict2items }}  {{ data | to_nice_yaml }}  {{ s | regex_replace('a','b') }}
{% for h in groups['web'] %}server {{ hostvars[h]['ansible_host'] }}:80;{% endfor %}
{% if x is defined %}...{% elif y %}...{% else %}...{% endif %}
```

## Roles and collections

```bash
ansible-galaxy init roles/web
ansible-galaxy collection list
ansible-galaxy collection install community.docker
ansible-galaxy install -r requirements.yml          # roles
ansible-galaxy collection install -r requirements.yml
ansible-doc -l | grep docker
ansible-doc community.docker.docker_container
```

## Vault

```bash
ansible-vault create group_vars/workers/vault.yml
ansible-vault view | edit | encrypt | decrypt | rekey <file>
ansible-vault encrypt_string 'S3cret!' --name 'db_password'
ansible-playbook site.yml --ask-vault-pass
ansible-playbook site.yml --vault-password-file ~/.vault_pass
# ansible.cfg: vault_password_file = ~/.vault_pass
```

## Quality

```bash
ansible-lint
ansible-lint --profile production site.yml roles/
yamllint .
```

## ansible.cfg

```ini
[defaults]
inventory = ./inventory.ini
remote_user = ubuntu
private_key_file = ~/.ssh/ansible-key
host_key_checking = False
interpreter_python = auto_silent
forks = 10
# vault_password_file = ~/.vault_pass

[ssh_connection]
pipelining = True
```

Config search order (first found wins): `ANSIBLE_CONFIG` → `./ansible.cfg` → `~/.ansible.cfg` → `/etc/ansible/ansible.cfg`.
