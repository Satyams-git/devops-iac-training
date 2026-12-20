# Module 01 – Ansible Basics: Architecture, YAML, Inventory and Ad-hoc Commands

**Goal:** understand what Ansible is and how it works, write valid YAML, create an inventory, and run your first commands against both workers.

**Lab code:** [`labs/01-basics`](../labs/01-basics) – `inventory.ini`
**Needs:** the lab from [Module 00](00-lab-setup.md).

---

## 1. What is Ansible?

Ansible is an open-source IT automation tool maintained by Red Hat. You describe the **final state** a server should be in; Ansible works out how to get there.

It is mainly used for:

- **Configuration management** – install software, manage config files, keep all servers identical
- **Application deployment** – roll out a new app version to many servers the same way
- **Task automation / orchestration** – multi-step jobs such as "back up DB → update app → restart service"

> One line to remember: you tell Ansible **what** you want; Ansible decides **how**.

### Ansible vs Terraform

| | Terraform | Ansible |
|---|---|---|
| Main job | **Provision** infrastructure (VPC, EC2, S3, EKS) | **Configure** servers and **deploy** apps |
| Style | Declarative, with a state file | Mostly declarative tasks, no state file (checks the real server each run) |
| Typical question | "Which servers/networks should exist?" | "What should be installed and running on them?" |

They work best **together**: Terraform creates the servers, Ansible configures them – exactly what the [capstone project](../../capstone/README.md) does.

---

## 2. Architecture

```mermaid
flowchart LR
    subgraph CN["Control node (Ansible-Master)"]
      INV[inventory.ini]
      PB[playbooks / ad-hoc commands]
      MOD[modules]
    end
    CN -- "SSH (22) + small Python program" --> W1[Managed node<br/>worker1]
    CN -- "SSH (22) + small Python program" --> W2[Managed node<br/>worker2]
    W1 -- "JSON result" --> CN
    W2 -- "JSON result" --> CN
```

| Part | What it is |
|---|---|
| **Control node** | The machine where Ansible is installed and commands run. Must be Linux/macOS (Windows users use WSL or a Linux VM – here, the master EC2) |
| **Managed nodes** | The servers Ansible manages. They only need **SSH** and **Python 3** – nothing else installed |
| **Inventory** | The list of managed nodes, their addresses and groups |
| **Module** | A ready-made unit of work (`apt`, `service`, `copy`, `template`, `user`…) |

How one task runs: Ansible connects over SSH → copies a small Python program for the module → runs it → gets a JSON result → removes the program → shows `ok`/`changed`/`failed`.

---

## 3. Agentless

| | Agent-based (Puppet, Chef) | Ansible (agentless) |
|---|---|---|
| On every target | An agent installed and running | Nothing (SSH + Python) |
| Maintenance | Keep agents updated | Only the control node |
| New server | Install agent + register it | Add its IP to the inventory |
| Network | Extra port (e.g. Puppet 8140) | SSH port 22 (WinRM/SSH for Windows) |
| Failure point | Agent crashes → server unmanaged | No agent to crash |

Trade-off: Ansible **pushes** changes when you run it; agent tools **pull** continuously. For continuous enforcement with Ansible you schedule runs (cron, CI/CD, AWX/Automation Platform).

---

## 4. Idempotency

**Idempotent** = running the same task many times gives the same result; if the server is already in the desired state, Ansible does nothing.

Task "nginx must be installed":

- 1st run: nginx missing → installs it → **changed**
- 2nd run: nginx present → does nothing → **ok**

So you can re-run playbooks safely – after a failure, after adding a server, or every night. You will see this live in Module 02.

Most modules are idempotent. `command` and `shell` are **not** automatically – Ansible cannot know what your command changed (Module 02 shows how to handle that).

---

## 5. Building blocks

| Component | What it is | Example |
|---|---|---|
| Inventory | Servers and groups | `inventory.ini` |
| Playbook | YAML file with one or more plays | `install_nginx.yml` |
| Play | Maps a group of hosts to tasks | "on `workers`, install nginx" |
| Task | One call of a module | "apt: name=nginx" |
| Module | The code that does the work | `apt`, `service`, `template` |
| Handler | Task that runs only when notified | "reload nginx if the config changed" |
| Variable | Reusable value | `web_port: 80` |
| Role | Standard folder structure to package tasks, vars, templates (Module 04) | `roles/docker` |
| Collection | Distribution package of modules/roles/plugins | `community.docker`, `amazon.aws` |

---

## 6. YAML – the language of playbooks

Three rules:

**1. Indent with spaces only – never tabs.** Use 2 spaces per level.

```yaml
tasks:                 # level 0
  - name: Do work      # 2 spaces
    apt:               # 4 spaces
      name: nginx      # 6 spaces
```

**2. `key: value` – one space after the colon.**

```yaml
name: nginx    # correct
name:nginx     # wrong
```

**3. List items start with `- `.**

```yaml
packages:
  - git
  - curl
  - tree
```

A complete play:

```yaml
---
- name: Install nginx          # play name
  hosts: workers               # which inventory group
  become: true                 # use sudo
  tasks:
    - name: Install nginx      # task name
      apt:                     # module
        name: nginx            # module parameter
        state: present         # desired state
```

More YAML you will meet:

| Syntax | Meaning |
|---|---|
| `---` | Start of a YAML document |
| `# text` | Comment |
| `true` / `false` | Booleans (older code uses `yes`/`no` – prefer `true`/`false`) |
| `"{{ var }}"` | A Jinja2 expression – **quote** it when the value starts with `{{` |
| `key: >` | Folded block: following lines joined into one line |
| `key: \|` | Literal block: newlines kept (scripts, file content) |

### Vim survival kit

| Keys | Action |
|---|---|
| `vim file.yml` | Open / create |
| `i` | Insert mode (type) |
| `Esc` | Back to normal mode |
| `:wq` | Save and quit |
| `:q!` | Quit without saving |
| `dd` / `u` | Delete line / undo |
| `:set paste` | Before pasting – keeps indentation |

Tip: `echo "set expandtab tabstop=2 shiftwidth=2" >> ~/.vimrc` – the Tab key then inserts spaces.

---

## 7. Hands-on: inventory

On the master:

```bash
cd ~/devops-iac-training/ansible/labs/01-basics
vim inventory.ini
```

Replace the placeholders with your workers' **private** IPs:

```ini
[workers]
worker1 ansible_host=<WORKER1-PRIVATE-IP>
worker2 ansible_host=<WORKER2-PRIVATE-IP>

[workers:vars]
ansible_user=ubuntu
ansible_ssh_private_key_file=~/.ssh/ansible-key
```

| Part | Meaning |
|---|---|
| `[workers]` | Group name – used as `hosts: workers` |
| `worker1` | Alias – shown in all output |
| `ansible_host=` | Real address |
| `[workers:vars]` | Variables for every host in the group |
| `ansible_user` | SSH user |
| `ansible_ssh_private_key_file` | Private key to use |

Ansible's default inventory is `/etc/ansible/hosts`, but every real project keeps **its own** inventory file next to its playbooks.

Copy it into the other lab folders so you edit IPs only once:

```bash
for d in ../02-playbooks ../03-docker ../04-roles-vault; do cp inventory.ini $d/; done
```

Check the inventory:

```bash
ansible-inventory -i inventory.ini --graph
```

```
@all:
  |--@ungrouped:
  |--@workers:
  |  |--worker1
  |  |--worker2
```

Other inventory forms you will see:

```ini
[web]
web[01:05].example.com      # range: web01 ... web05

[db]
db1 ansible_host=10.0.2.10 ansible_port=2222

[prod:children]             # group of groups
web
db
```

The same inventory in YAML (`inventory.yml`):

```yaml
workers:
  hosts:
    worker1:
      ansible_host: 172.31.10.11
    worker2:
      ansible_host: 172.31.10.12
  vars:
    ansible_user: ubuntu
```

Every host is also in the built-in groups `all` and (if in no other group) `ungrouped`.

---

## 8. Hands-on: first command – ping

```bash
ansible -i inventory.ini workers -m ping
```

```
worker1 | SUCCESS => {
    "changed": false,
    "ping": "pong"
}
worker2 | SUCCESS => {
    "changed": false,
    "ping": "pong"
}
```

This is **not** an ICMP ping: Ansible logged in over SSH and ran Python. `pong` means the node is ready for Ansible.

---

## 9. Hands-on: ad-hoc commands

An ad-hoc command runs **one module once** without a playbook:

```
ansible -i <inventory> <hosts> -m <module> -a "<arguments>" [-b]
```

Without `-m`, the module is `command`. `-b` (become) = run with sudo.

| Command | Does |
|---|---|
| `ansible -i inventory.ini workers -a "uptime"` | Uptime of both workers |
| `ansible -i inventory.ini workers -a "hostname"` | `ansible-worker-1`, `ansible-worker-2` |
| `ansible -i inventory.ini workers -a "df -h"` | Disk usage |
| `ansible -i inventory.ini workers -a "free -m"` | Memory |
| `ansible -i inventory.ini worker1 -a "touch /tmp/testfile"` | Only on worker1 |
| `ansible -i inventory.ini workers -m apt -a "name=tree state=present update_cache=true" -b` | Install a package |
| `ansible -i inventory.ini workers -m service -a "name=cron state=started" -b` | Ensure a service runs |
| `ansible -i inventory.ini workers -m fetch -a "src=/etc/hostname dest=/tmp/fetched/"` | Copy files **from** workers to the master |
| `ansible -i inventory.ini workers -m shell -a "ps aux --sort=-%mem \| head -5"` | Pipes need the `shell` module |
| `ansible -i inventory.ini workers -m setup -a "filter=ansible_distribution*"` | Facts (Module 02) |

Run the `apt` command twice: first `"changed": true`, then `"changed": false` – idempotency.

After `fetch`: `ls -R /tmp/fetched/` → a folder per host (`worker1/etc/hostname`, `worker2/etc/hostname`).

### command vs shell

| `command` (default) | `shell` |
|---|---|
| Runs the program directly | Runs through `/bin/sh` |
| No pipes `\|`, `&&`, `>`, `$VAR` | All shell features work |
| Safer – prefer it | Only when you need shell features |

`ansible workers -a "uname -a && whoami"` fails with the command module – use `-m shell`.

### Module documentation

```bash
ansible-doc ping
ansible-doc apt          # examples at the end
ansible-doc -l | wc -l   # how many modules are installed
```

---

## 10. Common errors

| Error | Cause | Fix |
|---|---|---|
| `UNREACHABLE! ... Permission denied (publickey)` | Wrong key path or user in the inventory | Test manually: `ssh -i ~/.ssh/ansible-key ubuntu@<ip>` |
| `UNREACHABLE! ... Connection timed out` | Wrong IP, or SG blocks master → worker | Private IP; SG self-referencing SSH rule |
| `Could not match supplied host pattern` | Group name typo or inventory not passed | `-i inventory.ini`; `ansible-inventory --graph` |
| `[WARNING]: No inventory was parsed` | Wrong inventory path | Check the file name/folder |
| `Host key checking is enabled ...` prompt | First connection to a host | Type `yes`, or set `host_key_checking = False` in `ansible.cfg` (Module 02) |
| `"msg": "non-zero return code"` with pipes | `command` module cannot pipe | Use `-m shell` |
| `Missing sudo password` / `Permission denied` | Task needs root | Add `-b` |

---

## Checklist

- [ ] `inventory.ini` has both workers' private IPs (and is copied to labs 02–04)
- [ ] `ansible-inventory --graph` shows the `workers` group
- [ ] `ansible -m ping` → `pong` from both
- [ ] Ad-hoc commands run; you know when to use `shell` instead of `command`

## Practice questions

1. Which protocol does Ansible use to talk to Linux managed nodes?
2. What must be installed on a managed node?
3. What does "agentless" mean, and what is one disadvantage?
4. A task returns `ok` instead of `changed` on the second run. What does that tell you?
5. Can you use tabs in YAML?
6. Why does `ansible workers -a "cat /etc/hosts | grep 127"` not work as expected?
7. Why does the inventory use private IPs?
8. What is the difference between `[workers]` and `[workers:vars]`?
9. What does `-b` do?
10. How is Ansible different from Terraform, and how do they work together?
