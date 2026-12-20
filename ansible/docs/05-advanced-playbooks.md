# Module 05 – Advanced Playbooks: Error Handling, Reuse, Delegation, Facts and Rolling Changes

**Goal:** write playbooks that survive real-world problems: handle failures cleanly, reuse task files, run steps on another machine, compute and look up data, and roll changes out one server at a time. Finish with how Ansible is tested and run in CI/CD.

**Lab code:** [`labs/05-advanced`](../labs/05-advanced) – runs on the same workers as Modules 01–04.

| File | Teaches |
|---|---|
| `error_handling.yml` | `block` / `rescue` / `always`, `failed_when` |
| `includes.yml` + `tasks/` | `include_tasks` vs `import_tasks`, loops over task files |
| `delegation.yml` | `delegate_to`, `run_once`, `wait_for`, `hostvars` |
| `facts_lookups.yml` + `files/app.fact` | `set_fact`, lookups, custom facts |
| `rolling.yml` | `serial`, `max_fail_percentage`, `until`/`retries`, `async` |
| `site.yml` | `import_playbook` – runs all parts |

> Lab instances terminated after Module 04? Recreate them quickly with [`labs/00-lab-setup-terraform`](../labs/00-lab-setup-terraform).

---

## 1. Error handling

By default, when a task fails on a host, **that host stops** and the others continue. Real playbooks need more control.

### block / rescue / always

Like `try / catch / finally` in programming:

```yaml
- name: Install the monitoring tool (with a fallback)
  block:
    - name: Try the preferred package
      ansible.builtin.apt:
        name: "{{ preferred_package }}"
  rescue:
    - name: Explain what failed
      ansible.builtin.debug:
        msg: "Task '{{ ansible_failed_task.name }}' failed - installing {{ fallback_package }} instead"
    - name: Install the fallback package
      ansible.builtin.apt:
        name: "{{ fallback_package }}"
  always:
    - name: Write a status file (runs on success AND failure)
      ansible.builtin.copy:
        dest: /tmp/monitoring-install.log
        content: "Monitoring install attempted on {{ inventory_hostname }}\n"
```

```mermaid
flowchart LR
    B[block tasks] -->|all ok| A[always]
    B -->|a task fails| R[rescue tasks] --> A
    R -->|rescue fails too| F[host failed] 
    A --> N[next task]
```

- If `rescue` succeeds, the host counts as **ok** (recap shows `rescued=1`).
- Inside `rescue`: `ansible_failed_task` and `ansible_failed_result` describe the error.
- A `block` can also group tasks to share `when`, `become` or `tags`.

### Deciding what "failed" and "changed" mean

```yaml
- name: grep exit code 1 (no match) is not an error
  ansible.builtin.command: grep -c "PermitRootLogin" /etc/ssh/sshd_config
  register: grep_result
  changed_when: false
  failed_when: grep_result.rc not in [0, 1]
```

| Keyword | Use |
|---|---|
| `failed_when: <condition>` | Define failure yourself (better than `ignore_errors`) |
| `changed_when: <condition>` | Define "changed" yourself |
| `ignore_errors: true` | Continue after any failure – hides real problems, avoid |
| `ignore_unreachable: true` | Continue when a host is unreachable |
| `any_errors_fatal: true` (play) | One failure stops **all** hosts – for steps that must succeed everywhere |
| `max_fail_percentage: 20` (play) | Stop when more than 20 % of a batch fails |

---

## 2. Reusing tasks: import vs include

| | `import_tasks` / `import_playbook` / `import_role` | `include_tasks` / `include_role` |
|---|---|---|
| When processed | **Static** – when the playbook is read | **Dynamic** – when the task is reached |
| File name from variables/facts | Only variables known at parse time | Yes, even facts: `tasks/{{ ansible_facts['os_family'] \| lower }}.yml` |
| Loops | No | Yes |
| `--list-tasks`, `--start-at-task` | See the inner tasks | Inner tasks not visible before running |
| Tags / `when` on the statement | Applied to **every** inner task | Applied to the include itself |

```yaml
- name: Install packages for this OS family
  ansible.builtin.include_tasks: "tasks/{{ ansible_facts['os_family'] | lower }}.yml"

- name: Create the team users
  ansible.builtin.include_tasks: tasks/create_user.yml
  loop: "{{ team_users }}"
  loop_control:
    loop_var: user_item          # avoids clashing with "item" inside the file
```

`import_playbook` builds a master playbook from smaller ones – `site.yml` in this lab, or a company's `site.yml` that imports `webservers.yml`, `dbservers.yml`…

Rule of thumb: **import** for fixed structure, **include** when something must be decided at run time.

---

## 3. Delegation: running a step somewhere else

| Keyword | Does |
|---|---|
| `delegate_to: localhost` | Run this task on the control node (or any other host) – but still "for" the current host, with its variables |
| `run_once: true` | Run the task for the first host only (still applies to the whole play) |
| `local_action:` | Short form of `delegate_to: localhost` |
| `wait_for` | Wait for a port, file or text – e.g. after a reboot or a service start |
| `hostvars['worker2']` | Read another host's variables and facts |
| `ansible_play_hosts` | Hosts still active in this play |

Typical real uses:

- Remove a server from a **load balancer** before updating it, add it back afterwards (the capstone does this with the AWS target group).
- Call an API or send a chat message **once** per deployment.
- Wait from the control node until a web server answers.

```yaml
- name: Write one report about ALL workers on the master (runs once)
  ansible.builtin.copy:
    dest: /tmp/fleet-report.txt
    content: |
      {% for h in ansible_play_hosts %}
      {% set f = hostvars[h]['ansible_facts'] %}
      {{ h }}: {{ f['distribution'] }} {{ f['distribution_version'] }}, {{ f['memtotal_mb'] }} MB RAM
      {% endfor %}
  delegate_to: localhost
  run_once: true
  become: false          # no sudo needed on the master
```

---

## 4. set_fact, lookups and custom facts

### set_fact

Creates a variable **during** the run (per host, high priority):

```yaml
- name: Compute values with set_fact
  ansible.builtin.set_fact:
    ram_gb: "{{ (ansible_facts['memtotal_mb'] / 1024) | round(1) }}"
    size_class: "{{ 'small' if ansible_facts['memtotal_mb'] < 2048 else 'large' }}"
```

### Lookups

Lookups read data **on the control node**:

| Lookup | Example |
|---|---|
| `file` | `lookup('ansible.builtin.file', 'files/id_rsa.pub')` |
| `env` | `lookup('ansible.builtin.env', 'HOME')` |
| `pipe` | `lookup('ansible.builtin.pipe', 'date +%F')` |
| `template` | Render a template into a variable |
| `password` | Generate and store a random password: `lookup('ansible.builtin.password', 'creds/db length=20')` |
| `amazon.aws.aws_ssm` / `aws_secret` | Read from SSM Parameter Store / Secrets Manager |

### Custom (local) facts

Put an INI or JSON file ending in `.fact` into `/etc/ansible/facts.d/` on a managed node. On the next fact gathering it appears under `ansible_local`:

```ini
# /etc/ansible/facts.d/app.fact
[app]
name=demo-shop
team=platform
```

```yaml
msg: "App {{ ansible_local['app']['app']['name'] }} owned by {{ ansible_local['app']['app']['team'] }}"
```

Useful to store "what is installed here" information that other playbooks can read.

---

## 5. Rolling changes

Default: each task runs on **all** hosts at once. Updating all web servers at the same moment = downtime.

```yaml
- name: Rolling restart, one worker at a time
  hosts: workers
  serial: 1                  # or "25%", or [1, 5, "100%"] (canary first)
  max_fail_percentage: 0     # stop everything if a batch fails
```

```mermaid
sequenceDiagram
    participant A as Ansible
    participant W1 as worker1
    participant W2 as worker2
    A->>W1: batch 1: restart + health check
    W1-->>A: healthy
    A->>W2: batch 2: restart + health check
    W2-->>A: healthy
```

If worker1 fails its health check, worker2 is never touched – the problem stays on one server.

Waiting for health:

```yaml
- name: Wait until the site answers again before moving on
  ansible.builtin.uri:
    url: "http://{{ ansible_host }}/"
    status_code: 200
  delegate_to: localhost
  register: health
  retries: 10
  delay: 3
  until: health.status == 200
```

**async / poll** – for long tasks (big downloads, backups) that would otherwise hit SSH timeouts:

```yaml
- name: A long task in the background
  ansible.builtin.command: /usr/local/bin/backup.sh
  async: 3600   # max run time in seconds
  poll: 30      # check every 30 s (poll: 0 = fire and forget, check later with async_status)
```

---

## 6. Testing and running Ansible like a team

| Tool | What it does |
|---|---|
| `ansible-lint` | Static checks (Module 04) |
| `--check --diff` | Dry run against real servers |
| **Molecule** | Tests a **role**: creates a throw-away container/VM, runs the role, runs it again to prove idempotency, runs verify tests, destroys everything |
| **CI pipeline** | Lint + syntax check on every pull request; deploy on merge |
| **AWX / Red Hat Ansible Automation Platform** | Web UI + API: inventories, credentials vault, scheduled jobs, approvals, audit logs, RBAC |

Molecule in short:

```bash
pipx install molecule
pipx inject molecule molecule-plugins[docker]
cd roles/web
molecule init scenario --driver-name docker
molecule test      # create -> converge -> idempotence -> verify -> destroy
```

A minimal GitHub Actions job for an Ansible repository:

```yaml
name: ansible-ci
on: [pull_request]
jobs:
  lint:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v5
      - run: pipx install ansible-core && pipx install ansible-lint
      - run: ansible-galaxy collection install -r requirements.yml
      - run: ansible-lint --profile production
      - run: ansible-playbook site.yml --syntax-check -i localhost,
```

Deploying from CI needs SSH access to the servers (a deploy key stored as a CI secret, or AWS SSM as the connection) and the vault password as a CI secret.

---

## 7. Hands-on lab

```bash
cd ~/devops-iac-training/ansible/labs/05-advanced
cp ../01-basics/inventory.ini .
ansible workers -m ping
```

### Part 1 – Error handling

```bash
ansible-playbook error_handling.yml
```

```
TASK [Try the preferred package]       fatal: [worker1]: FAILED! => {"msg": "No package matching 'monitoring-agent-that-does-not-exist' is available"}
TASK [Explain what failed ...]         ok: "Task 'Try the preferred package' failed - installing htop instead"
TASK [Install the fallback package]    ok/changed
TASK [Write a status file ...]         changed
TASK [Show the grep result]            "PermitRootLogin lines: 1 (rc=0)"
PLAY RECAP
worker1 : ok=7 changed=1 unreachable=0 failed=0 skipped=0 rescued=1 ignored=0
```

The red `fatal` is expected – the recap shows `failed=0`, `rescued=1`.

Experiment: `ansible-playbook error_handling.yml -e preferred_package=tree` → the block succeeds, `rescue` is skipped, `always` still runs.

### Part 2 – Includes

```bash
ansible-playbook includes.yml --list-tasks     # import shows the inner task, include does not
ansible-playbook includes.yml --skip-tags cleanup
ssh -i ~/.ssh/ansible-key ubuntu@<WORKER1-PRIVATE-IP> "id dev1; getent passwd dev2"
ansible-playbook includes.yml --tags cleanup   # only the imported remove task runs
```

`include_tasks` picked `tasks/debian.yml` from the `os_family` fact. On Amazon Linux it would load `tasks/redhat.yml` – same playbook.

### Part 3 – Delegation

```bash
ansible-playbook delegation.yml
cat /tmp/fleet-report.txt          # on the master
```

The `uri` and `wait_for` tasks show `ok: [worker1 -> localhost]` – executed on the master, for each worker. The report task runs **once** but lists both workers.

### Part 4 – Facts and lookups

```bash
ansible-playbook facts_lookups.yml
ansible worker1 -m setup -a "filter=ansible_local"
```

The lookup values (user, date) are the **master's**, the same for both workers. The custom fact is now read on every fact gathering.

### Part 5 – Rolling changes

```bash
ansible-playbook rolling.yml
```

Watch the output: the play header appears **twice** – one batch per worker. worker2 starts only after worker1's health check passed and its 15-second async task finished.

Experiment: in `rolling.yml` change `serial: 1` to `serial: 2` and compare.

### Everything at once

```bash
ansible-playbook site.yml
```

### Cleanup

```bash
ansible-playbook cleanup.yml
```

**End of the Ansible course** – remove the lab in AWS: terminate the 3 instances, delete the key pair `ansible-key` and the security group `ansible-sg` (or `terraform destroy` in `labs/00-lab-setup-terraform`), and delete `~/.vault_pass`.

---

## 8. Common errors

| Error | Cause | Fix |
|---|---|---|
| Recap shows `failed=1` although there is a `rescue` | The rescue task itself failed | Read the rescue task's error |
| `'ansible_failed_task' is undefined` | Used outside `rescue` | Only available in `rescue` |
| `Could not find or access 'tasks/xyz.yml'` | Include file name built from a fact that differs | `debug` the fact; add the missing file |
| `conflicting action statements` with `loop` on `import_tasks` | Imports cannot loop | Use `include_tasks` |
| Delegated task asks for sudo password on the master | `become` inherited from the play | `become: false` on the delegated task |
| `Connection refused` in `uri` from the master | Service not up yet, or SG blocks master → worker on 80 | `retries`/`until`; check `ansible-sg` |
| `async task did not complete within the requested time` | `async` too small | Increase `async` |
| `'ansible_local' is undefined` | Facts not re-gathered after adding the fact file | `ansible.builtin.setup` with `filter: ansible_local` |

---

## Checklist

- [ ] block/rescue/always: saw `rescued=1`
- [ ] `failed_when` instead of `ignore_errors`
- [ ] `include_tasks` chose the task file from a fact; loop over a task file
- [ ] Delegated tasks ran on the master; `run_once` report created
- [ ] `set_fact`, lookups and a custom fact used
- [ ] Rolling update with `serial: 1` and a health check
- [ ] Cleanup done

## Practice questions

1. How does `block/rescue/always` map to try/catch/finally?
2. Why is `failed_when` better than `ignore_errors`?
3. Give two differences between `import_tasks` and `include_tasks`.
4. When would you use `delegate_to: localhost` together with `run_once: true`?
5. Where does a lookup run – on the control node or on the managed node?
6. How do you create a custom fact, and how do you read it?
7. What do `serial: 1` and `max_fail_percentage: 0` achieve together?
8. Why do the health-check tasks use `until` / `retries`?
9. What does Molecule test that ansible-lint cannot?
10. What does AWX / Ansible Automation Platform add on top of the command line?
