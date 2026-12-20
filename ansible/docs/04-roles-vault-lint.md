# Module 04 – Roles, Variable Precedence, Jinja2, Vault and ansible-lint

**Goal:** turn the Module 03 project into a production-style **role-based** project, keep a secret encrypted with **Ansible Vault**, write smarter **Jinja2** templates, and check quality with **FQCN** and **ansible-lint**.

**Lab code:** [`labs/04-roles-vault`](../labs/04-roles-vault)

```
04-roles-vault/
├── ansible.cfg
├── inventory.ini
├── requirements.yml
├── site.yml                     # applies the 3 roles
├── cleanup.yml
├── group_vars/workers/
│   ├── vars.yml                 # plain variables
│   └── vault.yml.example        # you create the real, encrypted vault.yml
├── host_vars/worker1.yml, worker2.yml
└── roles/
    ├── common/   defaults/ tasks/ templates/motd.j2
    ├── docker/   defaults/ tasks/
    └── app/      defaults/ tasks/
```

---

## 1. Roles

A **role** is a folder with a fixed structure that holds everything for one job ("install Docker"): tasks, variables, templates, handlers. Any playbook uses it with one line.

```
roles/docker/
├── tasks/main.yml       # the tasks (required)
├── handlers/main.yml    # handlers
├── defaults/main.yml    # default variables – LOWEST priority, meant to be overridden
├── vars/main.yml        # fixed role variables – high priority
├── templates/           # .j2 files – template: src: x.j2 looks here
├── files/               # static files – copy: src: x looks here
└── meta/main.yml        # role info and dependencies
```

Ansible loads each `main.yml` automatically – no paths needed.

```yaml
# site.yml
- name: Complete setup of the workers (roles)
  hosts: workers
  become: true
  roles:
    - common     # packages + login banner
    - docker     # Docker engine
    - app        # the container
```

| One big playbook | Roles |
|---|---|
| Everything in one file | One folder per job |
| Reuse by copy-paste | Drop the role into any project |
| Many merge conflicts | People work on different roles |
| Hard to test | Each role testable on its own (Molecule) |

Thousands of ready-made roles and collections are on **Ansible Galaxy** (galaxy.ansible.com), installed with `ansible-galaxy` – usually listed in `requirements.yml`:

```yaml
collections:
  - name: community.docker
roles:
  - name: geerlingguy.docker
```

```bash
ansible-galaxy install -r requirements.yml
```

**Collections vs roles:** a *collection* is the distribution format (modules + plugins + roles), e.g. `community.docker`, `amazon.aws`. A *role* is a reusable set of tasks.

---

## 2. Where to put variables – and who wins

From **lowest** to **highest** priority (the most important levels):

| Place | Use for |
|---|---|
| `roles/x/defaults/main.yml` | Role defaults the user may override |
| inventory `group_vars/all` → `group_vars/<group>` | Values for every host / a group |
| inventory `host_vars/<host>` | One host |
| facts | Discovered from the host |
| play `vars:` / `vars_files:` | One play |
| `roles/x/vars/main.yml` | Role constants |
| `set_fact` / `register` | Computed during the run |
| `-e` extra vars | Command-line override – **always wins** |

Rule of thumb: **defaults in the role, environment values in `group_vars`/`host_vars`, emergency override with `-e`.**

`group_vars/workers/` can be a **folder**: every `.yml` inside is loaded. We use that to keep plain variables (`vars.yml`) and secrets (`vault.yml`) apart.

Check what a host really gets: `ansible-inventory --host worker1`, or in a play `- debug: var=app_host_port`.

---

## 3. Jinja2 – loops, conditions, filters

`roles/common/templates/motd.j2`:

```jinja
==================================================
 {{ inventory_hostname | upper }}  (managed by Ansible)
 Environment : {{ env_name }}
 Installed tools:
{% for pkg in common_packages %}
   - {{ pkg }}
{% endfor %}
{% if app_name is defined %}
 App         : {{ app_name }} -> port {{ app_host_port }}
{% endif %}
==================================================
```

| Syntax | Meaning |
|---|---|
| `{{ x }}` | Print a value |
| `{{ x \| upper }}` | Filter |
| `{% for i in list %} … {% endfor %}` | Loop |
| `{% if x is defined %} … {% endif %}` | Condition |
| `{{ x \| default('none') }}` | Fallback when undefined |
| `{{ list \| join(', ') }}` | Join a list |
| `{{ groups['workers'] }}` | All hosts in a group (magic variable) |
| `{{ hostvars['worker1']['ansible_host'] }}` | Another host's variables |
| `{# comment #}` | Template comment |

`groups` and `hostvars` are how one server's config can list **other** servers (e.g. a load balancer listing all web servers – used in the capstone).

---

## 4. Ansible Vault

Passwords, API keys and tokens never go into Git in plain text. **Ansible Vault** encrypts files (AES-256); Ansible decrypts them in memory when you provide the vault password.

| Command | Does |
|---|---|
| `ansible-vault create file.yml` | New encrypted file (opens the editor) |
| `ansible-vault view file.yml` | Show decrypted |
| `ansible-vault edit file.yml` | Edit |
| `ansible-vault encrypt file.yml` | Encrypt an existing plain file |
| `ansible-vault decrypt file.yml` | Back to plain text (careful!) |
| `ansible-vault rekey file.yml` | Change the vault password |
| `ansible-vault encrypt_string 'secret' --name 'db_pass'` | Encrypt a single value to paste into a YAML file |
| `ansible-playbook site.yml --ask-vault-pass` | Ask for the password |
| `--vault-password-file ~/.vault_pass` / `vault_password_file` in `ansible.cfg` | Read it from a file |

**Best-practice pattern:**

```yaml
# group_vars/workers/vars.yml   (plain – grep finds where app_secret comes from)
app_secret: "{{ vault_app_secret }}"

# group_vars/workers/vault.yml  (encrypted)
vault_app_secret: "change-me-123"
```

The `vault_` prefix tells everyone the real value is in the vault.

`no_log: true` on a task hides its arguments/results (which contain the secret) from the screen and logs.

> ⚠ A secret passed as a container environment variable is visible with `docker inspect`. In production use Docker/Kubernetes secrets or read it at runtime from AWS Secrets Manager/SSM. The goal here is keeping the secret safe **in your Ansible code**.

---

## 5. FQCN and ansible-lint

**FQCN** (Fully Qualified Collection Name): `ansible.builtin.apt` instead of `apt`. It is unambiguous (two collections can have a module with the same short name) and required by the strict lint profiles. All roles in this lab use FQCN.

**ansible-lint** checks playbooks and roles against best practices: missing `changed_when` on commands, `ignore_errors`, missing FQCN, task names, YAML style, risky file permissions… Run it before every commit and in CI.

Profiles from least to most strict: `min` → `basic` → `moderate` → `safety` → `shared` → `production`.

---

## 6. Hands-on lab

```bash
cd ~/devops-iac-training/ansible/labs/04-roles-vault
cat inventory.ini                  # your IPs?
ansible workers -m ping
```

### Step 1 – The standard role structure

```bash
ansible-galaxy init /tmp/demo-role
tree /tmp/demo-role
```

You see `defaults files handlers meta tasks templates tests vars`, each with a `main.yml`. Our roles only need some of these folders (empty placeholder files cause lint warnings):

```bash
tree roles
```

Read each role's files: `common` (packages + motd template), `docker` (Docker engine), `app` (the container with the secret).

The `app` role (`roles/app/tasks/main.yml`):

```yaml
- name: Run the app container (secret from the vault)
  community.docker.docker_container:
    name: "{{ app_name }}"            # host_vars
    image: "{{ app_image }}"          # host_vars
    pull: always
    state: started
    restart_policy: "{{ app_restart_policy }}"   # role default
    published_ports:
      - "{{ app_host_port }}:{{ app_container_port }}"
    env:
      APP_ENV: "{{ env_name }}"       # group_vars/workers/vars.yml
      APP_SECRET: "{{ app_secret }}"  # -> vault_app_secret (vault.yml)
  no_log: true
```

### Step 2 – Create the encrypted vault file

```bash
ansible-vault create group_vars/workers/vault.yml
```

Enter a **new vault password** twice (e.g. `lab123` – remember it). In the editor write:

```yaml
---
vault_app_secret: "change-me-123"
```

Save (`Esc` → `:wq`). Then:

```bash
cat group_vars/workers/vault.yml          # $ANSIBLE_VAULT;1.1;AES256 + hex – unreadable
ansible-vault view group_vars/workers/vault.yml
```

### Step 3 – Run without the password (see the error)

```bash
ansible-playbook site.yml
ansible workers -m ping
```

Both fail: `Attempting to decrypt but no vault secrets found`. Every file in `group_vars/workers/` is loaded for **every** command – even ping.

### Step 4 – Real run

```bash
ansible-playbook site.yml --syntax-check --ask-vault-pass
ansible-playbook site.yml --ask-vault-pass
```

```
TASK [common : Install common packages]                     ok
TASK [common : Create the login message (motd) ...]         changed
TASK [docker : Install Docker and python3-requests]         ok
TASK [docker : Start Docker and enable it at boot]          ok
TASK [docker : Add the user to the docker group]            ok
TASK [app : Run the app container (secret from the vault)]  changed
PLAY RECAP
worker1 : ok=7  changed=2  failed=0
worker2 : ok=7  changed=2  failed=0
```

`common :`, `docker :`, `app :` show which role a task belongs to. Docker was installed in Module 03 → `ok`. The container was removed by the Module 03 cleanup → created again.

### Step 5 – Password file (no more typing)

```bash
echo 'lab123' > ~/.vault_pass      # your vault password
chmod 600 ~/.vault_pass
vim ansible.cfg                    # uncomment: vault_password_file = ~/.vault_pass
ansible workers -m ping
ansible-playbook site.yml          # changed=0
```

The password file lives **outside** the repository (in `~`) with mode 600, so it cannot be committed by accident. In CI/CD the password comes from a pipeline secret.

### Step 6 – Verify

- Browser: `http://<WORKER1-PUBLIC-IP>:8081` and `http://<WORKER2-PUBLIC-IP>:8082`
- Did the secret reach the container?
  ```bash
  ansible worker1 -m shell -a "docker inspect hello-app | grep APP_" -b
  ```
  → `"APP_ENV=training"`, `"APP_SECRET=change-me-123"`
- Login banner:
  ```bash
  ssh -i ~/.ssh/ansible-key ubuntu@<WORKER1-PRIVATE-IP>
  ```
  → `WORKER1 (managed by Ansible)`, the tool list and `App : hello-app -> port 8081`. `exit` back to the master.

### Step 7 – Change the secret

```bash
ansible-vault edit group_vars/workers/vault.yml   # change-me-456
ansible-playbook site.yml
```

Only the `app` task is `changed`: the env changed, so the module recreated the container. Check again with `docker inspect`.

### Step 8 – Variable precedence experiment

```bash
ansible-playbook site.yml -e app_host_port=8084 --limit worker1
```

worker1 now listens on 8084 (extra vars beat `host_vars`), and the motd shows 8084. Run `ansible-playbook site.yml --limit worker1` to go back to 8081.

### Step 9 – ansible-lint

```bash
sudo apt install -y pipx
pipx install ansible-lint
pipx ensurepath && source ~/.bashrc
ansible-lint --version

ansible-lint ../03-docker/deploy_apps_v1.yml
```

Warnings such as:

- `fqcn[action-core]` – use `ansible.builtin.apt`
- `no-changed-when` – command without `changed_when`
- `ignore-errors` – use `failed_when` instead

– exactly the problems you saw in Module 03.

```bash
ansible-lint --profile production site.yml roles/ cleanup.yml
```

```
Passed: 0 failure(s), 0 warning(s) ... Profile 'production' was required, and it passed.
```

Also try `ansible-lint /tmp/demo-role` – the empty `galaxy init` placeholders produce warnings (meta info etc.).

### Step 10 – Cleanup

```bash
ansible-playbook cleanup.yml
```

**Continuing with [Module 05](05-advanced-playbooks.md)?** Keep the instances (stop them if you pause). Otherwise, in AWS (or `terraform destroy` if you used Option B in Module 00):

1. EC2 → Instances → select the 3 → **Instance state → Terminate**
2. Key Pairs → `ansible-key` → Delete
3. Security Groups → `ansible-sg` → Delete (after the instances are gone)
4. Delete `~/.vault_pass` wherever you copied it; keep or delete the local private key – never share it.

---

## 7. Common errors

| Error | Cause | Fix |
|---|---|---|
| `the role 'app' was not found` | `roles/` not next to `site.yml` | Run from the lab folder; check the path |
| `Attempting to decrypt but no vault secrets found` | No vault password given | `--ask-vault-pass` or `vault_password_file` |
| `Decryption failed (no vault secrets were found that could decrypt)` | Wrong password | Use the right one; forgotten → recreate the file |
| `The vault password file ... was not found` | Path in `ansible.cfg` but no file | Create `~/.vault_pass` |
| `'vault_app_secret' is undefined` | vault.yml in the wrong place/name | `group_vars/workers/vault.yml` |
| `'app_name' is undefined` | host_vars missing | `host_vars/worker1.yml`, `worker2.yml` |
| `Could not find or access 'motd.j2'` | Template not in the role's `templates/` | `roles/common/templates/motd.j2` |
| Output shows `censored` | `no_log: true` | Expected; remove temporarily only to debug |
| `ansible-lint: command not found` | `~/.local/bin` not in PATH | `pipx ensurepath`, open a new shell |

---

## Checklist

- [ ] Explored a `galaxy init` role; ran `site.yml` with 3 roles
- [ ] Can explain defaults vs group_vars vs host_vars vs `-e`
- [ ] Login banner from a Jinja2 template with loop/if/filter
- [ ] Vault file created; saw the error without password; used a password file
- [ ] Secret change → only the app task changed
- [ ] ansible-lint: v1 warnings vs roles passing the production profile
- [ ] App containers removed (and AWS resources, if you stop here)

## Assignment – a `web` role

Convert the Module 02 website (nginx + templates + handler) into a role `roles/web`:

- `ansible-galaxy init roles/web`, fill in `meta/main.yml`, delete unused placeholder files
- `templates/nginx-site.conf.j2`, `templates/index.html.j2`, `handlers/main.yml` with `Reload nginx`
- `defaults/main.yml` with `nginx_port: 80` and `site_title`
- add `web` to `site.yml`; FQCN everywhere; `ansible-lint --profile production` passes; second run `changed=0`

## Practice questions

1. Which role folder has the lowest-priority variables?
2. Difference between `ansible-vault create` and `ansible-vault encrypt`?
3. Why is `no_log: true` on the app task?
4. Give an FQCN example and say why FQCN matters.
5. `host_vars` sets `app_host_port: 8081` and you pass `-e app_host_port=8084`. Which is used?
6. Why does even `ansible -m ping` fail once `vault.yml` exists in `group_vars/workers/`?
7. Why keep `vars.yml` and `vault.yml` separate with the `vault_` prefix?
8. What do `groups` and `hostvars` give you in a template?
9. Where should the vault password file live, and why?
10. What is the difference between a role and a collection?
