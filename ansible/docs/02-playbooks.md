# Module 02 – Playbooks: Modules, Templates, Handlers, Variables and Facts

**Goal:** write real playbooks: install nginx idempotently, deploy a templated website with a handler, use variables, facts, `register`, `when` and loops, and control runs with `ansible.cfg` and command-line flags.

**Lab code:** [`labs/02-playbooks`](../labs/02-playbooks)

| File | Teaches |
|---|---|
| `ansible.cfg` | Project configuration – no more `-i` |
| `install_nginx.yml` | First playbook, idempotency |
| `deploy_site.yml` + `templates/` | Variables, template, handler, tags, `-e` |
| `gather_info.yml` | Facts, `register`, `debug`, `when` |
| `install_packages.yml` | Loops, `register` with loops |

---

## 1. Ad-hoc command vs playbook

| Ad-hoc command | Playbook |
|---|---|
| One line in the terminal | A YAML file |
| One module, one job | Many tasks, a workflow |
| Quick checks | Deployments, automation |
| Not saved | Versioned in Git, reviewed |
| Must remember the command | Self-documenting |

---

## 2. Playbook structure

```yaml
---
- name: Play name                 # PLAY starts
  hosts: workers                  # which group
  become: true                    # sudo
  vars:                           # variables (optional)
    web_port: 80
  tasks:                          # run top to bottom
    - name: Task 1
      apt:                        # module
        name: nginx               # module arguments
        state: present
      notify: Reload nginx        # call a handler (only if changed)
  handlers:                       # run at the end of the play, only when notified
    - name: Reload nginx
      service:
        name: nginx
        state: reloaded
```

A playbook can contain several plays (e.g. one for `db` servers, then one for `web` servers). Tasks run **in order**, each task on **all hosts** before the next task starts (default strategy `linear`).

---

## 3. Common modules

| Module | Job | Key arguments |
|---|---|---|
| `apt` / `dnf` | Packages | `name`, `state: present/absent/latest`, `update_cache` |
| `service` / `systemd` | Services | `name`, `state: started/stopped/restarted/reloaded`, `enabled` |
| `copy` | Copy a file as-is (or `content:`) | `src`, `dest`, `mode`, `owner` |
| `template` | Render a Jinja2 file with variables | `src` (`.j2`), `dest`, `mode` |
| `file` | Folders, links, permissions, delete | `path`, `state: directory/absent/link`, `mode` |
| `lineinfile` | Ensure one line in a file | `path`, `regexp`, `line` |
| `user` / `group` | Linux users/groups | `name`, `groups`, `append` |
| `command` / `shell` | Run commands (not idempotent by themselves) | `cmd`, `creates`, `removes` |
| `debug` | Print a message or variable | `msg`, `var` |
| `uri` / `get_url` | Call an HTTP endpoint / download a file | `url`, `status_code` / `dest` |

Full docs and examples: `ansible-doc <module>`.

**Fully Qualified Collection Names (FQCN):** the full name of `apt` is `ansible.builtin.apt`. Short names are used in Modules 02–03 to keep things readable; Module 04 switches to FQCN as production code does.

### copy vs template

- `copy` → file copied unchanged.
- `template` → the file can contain `{{ variables }}`; Ansible renders it **per host**. Templates use the `.j2` extension and live in `templates/`.

```html
<h1>{{ site_title }}</h1>
<p>Server: {{ inventory_hostname }}</p>
<p>OS: {{ ansible_facts['distribution'] }}</p>
```

One template → a different page on each worker.

---

## 4. Variables

```yaml
vars:
  web_root: /var/www/html
  nginx_port: 80

tasks:
  - name: Create the index page
    template:
      src: templates/index.html.j2
      dest: "{{ web_root }}/index.html"
```

- `{{ name }}` is replaced at run time.
- If a value **starts** with `{{`, quote the whole value.
- Override from the command line: `-e nginx_port=8085` – **extra vars always win**.

Where variables can come from (more in Module 04): inventory, `group_vars/`, `host_vars/`, play `vars`, `vars_files`, role defaults, facts, `register`, `-e`.

---

## 5. Facts

Every play starts with **Gathering Facts**: Ansible collects OS, IPs, memory, CPUs, disks… from each host.

```bash
ansible -i inventory.ini workers -m setup -a "filter=ansible_distribution*"
```

| Fact | Example |
|---|---|
| `ansible_facts['hostname']` | `ansible-worker-1` |
| `ansible_facts['distribution']` | `Ubuntu` |
| `ansible_facts['distribution_version']` | `24.04` |
| `ansible_facts['default_ipv4']['address']` | `172.31.x.x` |
| `ansible_facts['memtotal_mb']` | `914` |
| `inventory_hostname` | `worker1` – a **magic variable** (the inventory alias), not a fact |

Turn facts off when you don't need them (faster): `gather_facts: false`.

---

## 6. register and changed_when

```yaml
- name: Run uptime and save the output
  command: uptime -p
  register: uptime_result
  changed_when: false          # it only reads – nothing changed

- name: Show the saved output
  debug:
    var: uptime_result.stdout
```

A registered variable has `.stdout`, `.stdout_lines`, `.stderr`, `.rc` (exit code), `.changed`, `.failed`; with a loop, `.results` (one entry per item).

`command`/`shell` always report **changed** because Ansible can't know what the command did. Fix it with:

- `changed_when: false` for read-only commands,
- `changed_when: "'Created' in result.stdout"` for a condition,
- `creates: /path` / `removes: /path` to skip the command when a file exists/doesn't exist.

---

## 7. Handlers

A handler runs **only** when a task that notifies it reports **changed**, and only **once**, at the **end of the play**.

```yaml
tasks:
  - name: Create the nginx site config from a template
    template:
      src: templates/nginx-site.conf.j2
      dest: /etc/nginx/sites-available/default
    notify: Reload nginx

handlers:
  - name: Reload nginx
    service:
      name: nginx
      state: reloaded
```

- Config changed → task **changed** → handler runs.
- Config unchanged → task **ok** → handler does not run → no reload, no downtime.
- The `notify` text must match the handler `name` **exactly** (case-sensitive).
- **reloaded** = re-read config without dropping connections; **restarted** = stop + start.
- Changing the HTML page needs no reload – nginx reads files on every request.
- If the play fails after a notify, handlers don't run. Force them with `--force-handlers`, or run them mid-play with `- meta: flush_handlers`.

---

## 8. Conditions (when) and loops

```yaml
- name: Only on Ubuntu
  debug:
    msg: "Ubuntu server"
  when: ansible_facts['distribution'] == "Ubuntu"

- name: Only on worker1
  debug:
    msg: "I am worker1"
  when: inventory_hostname == "worker1"
```

False condition → **skipping**. In `when` you write the expression **without** `{{ }}`.

```yaml
- name: Install several packages
  apt:
    name: "{{ item }}"
    state: present
  loop:
    - git
    - curl
    - tree
```

`item` = current element. Many modules accept a list directly, which is faster than a loop: `name: [git, curl, tree]`.

---

## 9. ansible.cfg

`labs/02-playbooks/ansible.cfg`:

```ini
[defaults]
inventory = ./inventory.ini
remote_user = ubuntu
private_key_file = ~/.ssh/ansible-key
host_key_checking = False
interpreter_python = auto_silent
```

Ansible uses the **first** config it finds (they are not merged):

1. `ANSIBLE_CONFIG` environment variable
2. `ansible.cfg` in the **current folder** ← we use this
3. `~/.ansible.cfg`
4. `/etc/ansible/ansible.cfg`

So always run commands **inside the lab folder**. Check with `ansible --version` → `config file = …`.

> Ansible ignores an `ansible.cfg` in a **world-writable** folder (security). On a shared/mounted folder you may see `Ansible is being run in a world writable directory … ignoring it`.

---

## 10. Reading output and useful flags

| Status | Meaning |
|---|---|
| `ok` | Ran, nothing changed (already in desired state) |
| `changed` | Ran and changed something |
| `skipping` | `when` was false |
| `failed` | Error – that host stops |
| `unreachable` | SSH failed |
| `ignored` | Failed, but `ignore_errors: true` |

`PLAY RECAP` sums it up per host: aim for `failed=0 unreachable=0`.

| Flag | Does |
|---|---|
| `--syntax-check` | Check YAML/structure – runs nothing |
| `--check` | Dry run – reports what would change |
| `--diff` | Shows line changes in files |
| `--tags deploy` / `--skip-tags x` | Run only / skip tagged tasks |
| `--limit worker1` | Only these hosts |
| `-e var=value` | Extra variables (highest priority) |
| `--list-tasks` / `--list-tags` / `--list-hosts` | Show without running |
| `--start-at-task "name"` / `--step` | Start later / confirm each task |
| `-v` … `-vvvv` | More detail (debugging SSH: `-vvvv`) |

---

## 11. Hands-on lab

```bash
cd ~/devops-iac-training/ansible/labs/02-playbooks
cat inventory.ini              # your IPs from Module 01?
ansible --version | grep "config file"
ansible workers -m ping        # no -i needed any more
```

### Playbook 1 – install nginx

```bash
ansible-playbook install_nginx.yml --syntax-check
ansible-playbook install_nginx.yml --check     # dry run
ansible-playbook install_nginx.yml
```

> In `--check` mode the service task may fail with `Could not find the requested service nginx` – nginx isn't really installed in a dry run. That is a known limitation of check mode.

First real run:

```
TASK [Update the APT cache (at most once per hour)]  changed: [worker1] changed: [worker2]
TASK [Install nginx]                                 changed: [worker1] changed: [worker2]
TASK [Start nginx and enable it at boot]             ok: [worker1] ok: [worker2]

PLAY RECAP
worker1 : ok=4  changed=2  unreachable=0  failed=0
worker2 : ok=4  changed=2  unreachable=0  failed=0
```

The service task is `ok`: Ubuntu starts and enables nginx on install, so it is already in the desired state. `ok=4` includes Gathering Facts.

Open `http://<WORKER1-PUBLIC-IP>` → "Welcome to nginx!".

**Run it again** → `changed=0`. That is idempotency (`cache_valid_time: 3600` keeps the cache update idempotent too).

### Playbook 2 – templated website with a handler

Look at `deploy_site.yml` and the two templates, then:

```bash
ansible-playbook deploy_site.yml --diff
```

```
TASK [Create the nginx site config from a template]  changed  (diff shows the new lines)
TASK [Create the index page from a template]         changed
RUNNING HANDLER [Reload nginx]                       changed
worker1 : ok=6  changed=3  failed=0
```

Open both workers in the browser: each shows **its own** hostname, OS and private IP – one template, two pages.

Experiments:

| Command | Expected |
|---|---|
| `ansible-playbook deploy_site.yml` | `changed=0`, handler does **not** run |
| `ansible-playbook deploy_site.yml -e nginx_port=8085` | Config changed → **RUNNING HANDLER [Reload nginx]**; `http://<IP>:8085` works, port 80 doesn't |
| `ansible-playbook deploy_site.yml` | Back to port 80 |
| Change `site_title` in the playbook, then `ansible-playbook deploy_site.yml --tags deploy` | Only Gathering Facts + index task run (`ok=2 changed=1`) |
| `ansible-playbook deploy_site.yml --limit worker1` | Only worker1 in the recap |
| `ansible-playbook deploy_site.yml --list-tasks` | Task list with tags |

### Playbook 3 – facts, register, when

```bash
ansible-playbook gather_info.yml
```

```
"msg": "worker1 -> Ubuntu 24.04, RAM 914 MB, CPU 2"
"uptime_result.stdout": "up 2 hours, 5 minutes"
"msg": "This is an Ubuntu server - we use the apt module"
"msg": "worker1 has little RAM - do not run big apps here"
```

Numbers depend on the instance type. With more than 2 GB RAM the last task shows **skipping**.

### Playbook 4 – loops

```bash
ansible-playbook install_packages.yml
```

```
ok: [worker1] => (item=git)
ok: [worker1] => (item=curl)
changed: [worker1] => (item=tree)
ok: [worker1] => (item=vim)
...
"msg": "tree -> /usr/bin/tree"
```

git, curl and vim are already on Ubuntu (`ok`); tree was installed earlier in Module 01 – if not, it shows `changed`. The verify task loops over `which_result.results`.

**Exercise:** rewrite the install task without a loop (`name: "{{ tools }}"`) and compare the run time.

---

## 12. Common errors

| Error | Cause | Fix |
|---|---|---|
| `Syntax Error while loading YAML` | Tab or wrong indentation | `--syntax-check` gives the line; in Vim `:set list` shows tabs as `^I` |
| `could not find expected ':'` | Missing space after `:` or broken quotes | Fix the line shown |
| `Could not match supplied host pattern` | Not in the lab folder → `ansible.cfg` not found | `cd` into the lab; `ansible --version` |
| `Missing sudo password` | Task needs root | `become: true` |
| `couldn't resolve module/action 'x'` | Module name typo / collection missing | `ansible-doc x` |
| `The task includes an option with an undefined variable` | Variable not defined / typo | Check `vars`, spelling |
| Handler did not run | Task was `ok`, or name mismatch | Exact name; did the file really change? |
| `Could not find or access 'templates/...'` | Wrong path | `templates/` next to the playbook |
| Browser can't open port 8085 | SG rule missing | Add 8081-8085 to `ansible-sg` |

---

## Checklist

- [ ] `ansible.cfg` works – `ansible workers -m ping` without `-i`
- [ ] `install_nginx.yml`: first run `changed=2`, second `changed=0`
- [ ] `deploy_site.yml`: per-worker page; handler only on config change
- [ ] Port changed with `-e`, and back
- [ ] Used `--tags`, `--limit`, `--diff`, `--check`
- [ ] Facts, `register`, `when` and loops understood

## Practice questions

1. Difference between the `copy` and `template` modules?
2. When exactly does a handler run? How many times?
3. What do you need so that playbooks run without `-i`?
4. Why does `command: cat /etc/os-release` always show changed, and how do you fix it?
5. `-e nginx_port=8085` vs `vars: nginx_port: 80` – which wins?
6. Difference between `state: reloaded` and `state: restarted`?
7. What is `inventory_hostname`, and how is it different from `ansible_facts['hostname']`?
8. Why can `--check` fail on a fresh server?
9. What does `cache_valid_time` do and why is it useful?
10. How do you run only the tasks tagged `deploy` on worker2?
