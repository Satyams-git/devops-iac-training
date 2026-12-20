# Module 03 – Real Deployment: Docker Apps with Ansible

**Goal:** install Docker on both workers and deploy a **different** containerised app to each one – first the naive way (`command` + `when`), see why it is not idempotent, then the right way (`host_vars` + the `community.docker.docker_container` module).

**Lab code:** [`labs/03-docker`](../labs/03-docker)

| App | Worker | Image | URL |
|---|---|---|---|
| hello-app | worker1 | `nginxdemos/hello` | `http://<WORKER1-PUBLIC-IP>:8081` |
| whoami-app | worker2 | `traefik/whoami` | `http://<WORKER2-PUBLIC-IP>:8082` |

Both are small public demo images that listen on port 80 and show which container/server answered.

---

## 1. Docker in 2 minutes

"It works on my laptop but not on the server" usually means different library versions. Docker packs the app **and** its dependencies into an **image**; a running image is a **container** – it runs the same everywhere.

| Concept | Meaning | Example |
|---|---|---|
| Image | Read-only blueprint (app + dependencies) | `nginxdemos/hello:latest` |
| Container | A running instance of an image | `hello-app` |
| Port mapping | Host port → container port | `-p 8081:80` |
| Registry | Image store | Docker Hub (`docker.io`), Amazon ECR |
| Tag | Image version | `:latest`, `:1.27` |

```bash
docker run -d --name hello-app -p 8081:80 nginxdemos/hello:latest
```

| Part | Meaning |
|---|---|
| `-d` | Detached – runs in the background |
| `--name hello-app` | Container name (used to stop/remove it) |
| `-p 8081:80` | Host 8081 → container 80 |

**Why Ansible?** Without it: SSH into worker1, install Docker, pull, run; repeat on worker2; repeat on 10 more servers. With Ansible: one playbook, one command, every server gets the right app on the right port.

```mermaid
flowchart LR
    M[Master<br/>ansible-playbook] -->|SSH| W1
    M -->|SSH| W2
    subgraph W1[worker1]
      D1[Docker] --> C1["hello-app<br/>8081→80"]
    end
    subgraph W2[worker2]
      D2[Docker] --> C2["whoami-app<br/>8082→80"]
    end
    H[(Docker Hub)] -.pull.-> D1 & D2
```

---

## 2. Version 1 concepts

### when + inventory_hostname

One playbook runs on both workers, but each needs a different app:

```yaml
- name: Pull the hello-app image on worker1
  command: docker pull {{ worker1_image }}
  when: inventory_hostname == "worker1"
```

On worker2 the condition is false → **skipping** (expected).

### ignore_errors

```yaml
- name: Remove the old hello-app container on worker1 (if any)
  command: docker rm -f {{ worker1_name }}
  ignore_errors: true
```

If the command fails, the play continues (`...ignoring`). Note: current Docker versions return exit code 0 for `docker rm -f` on a missing container, so you may never see `ignoring` – both are fine.

### Multi-line commands with `>`

```yaml
command: >
  docker run -d
  --name {{ worker1_name }}
  -p {{ worker1_port }}:{{ worker1_container_port }}
  {{ worker1_image }}
```

The lines are folded into one – just easier to read.

---

## 3. Why Version 1 is a problem – and Version 2

Version 1 pulls, deletes and recreates the containers on **every** run: always `changed`, a few seconds of downtime each time, and adding a third worker means three more `when` tasks. It is **not idempotent**.

Version 2 changes two things:

- **`host_vars/`** – each worker's app settings live in `host_vars/<alias>.yml`. Ansible loads that file automatically for that host – no `when` needed.
- **`community.docker.docker_container`** – compares the running container with the wanted one (image, ports, env, restart policy…). Same → `ok`, does nothing. Different → recreates it.

| Version 1 (`command`) | Version 2 (`docker_container`) |
|---|---|
| `changed` on every run | `changed` only when something differs |
| Container recreated every run → downtime | Untouched when correct |
| `when` per worker | `host_vars` per worker |
| New worker = 3 new tasks | New worker = 1 new host_vars file |
| `--check` mode useless | `--check` mode works |

`community.docker` comes with the `ansible` package (`ansible-galaxy collection list community.docker`). On the workers the module needs the Python `requests` library – the playbook installs `python3-requests`.

---

## 4. Hands-on lab

```bash
cd ~/devops-iac-training/ansible/labs/03-docker
ansible workers -m ping
ansible-galaxy collection list community.docker
```

Collection missing? `ansible-galaxy collection install -r requirements.yml`

Check the security group `ansible-sg` has inbound **8081-8085**.

### Part A – Version 1

Read `deploy_apps_v1.yml`, then:

```bash
ansible-playbook deploy_apps_v1.yml --syntax-check
ansible-playbook deploy_apps_v1.yml
```

> Don't use `--check` here: `command` tasks are skipped in check mode and Docker isn't installed yet, so it fails in confusing ways – one more reason for Version 2.

```
TASK [Install Docker]                           changed: [worker1] changed: [worker2]
TASK [Pull the hello-app image on worker1]      changed: [worker1] skipping: [worker2]
TASK [Pull the whoami-app image on worker2]     skipping: [worker1] changed: [worker2]
...
PLAY RECAP
worker1 : ok=7  changed=5  unreachable=0  failed=0  skipped=3  ignored=0
worker2 : ok=7  changed=5  unreachable=0  failed=0  skipped=3  ignored=0
```

`skipped=3` = the other worker's three tasks.

Verify:

```bash
ansible workers -a "docker ps" -b
```

`-b` is needed: the `docker` group membership only applies to **new** SSH sessions.

```
worker1 | CHANGED | rc=0 >>
CONTAINER ID  IMAGE                    ...  PORTS                  NAMES
a1b2c3d4e5f6  nginxdemos/hello:latest  ...  0.0.0.0:8081->80/tcp   hello-app
worker2 | CHANGED | rc=0 >>
...           traefik/whoami:latest    ...  0.0.0.0:8082->80/tcp   whoami-app
```

Browser: `http://<WORKER1-PUBLIC-IP>:8081` (nginx hello page with server name and address) and `http://<WORKER2-PUBLIC-IP>:8082` (plain text: hostname, IP, request headers).

**Run it again:** `changed=3` on each worker – pull, remove and run happen every time. `docker ps` shows "Up 5 seconds": the container was recreated. Not idempotent.

### Part B – Version 2

Look at the host variables:

```bash
cat host_vars/worker1.yml host_vars/worker2.yml
ansible-inventory --host worker1
```

```yaml
# host_vars/worker1.yml
app_name: hello-app
app_image: "nginxdemos/hello:latest"
app_host_port: 8081
app_container_port: 80
```

The file name must match the inventory alias **exactly**, and `host_vars/` must sit next to the playbook or the inventory.

The key task in `deploy_apps_v2.yml`:

```yaml
- name: Run the app container (values from host_vars)
  community.docker.docker_container:
    name: "{{ app_name }}"
    image: "{{ app_image }}"
    pull: always
    state: started
    restart_policy: unless-stopped
    published_ports:
      - "{{ app_host_port }}:{{ app_container_port }}"
```

| Parameter | Meaning |
|---|---|
| `pull: always` | Check the registry every run; recreate only if the image really changed |
| `state: started` | Container must exist and run |
| `restart_policy: unless-stopped` | Start again after a reboot of the worker |
| `published_ports` | `host:container` |

```bash
ansible-playbook deploy_apps_v2.yml --syntax-check
ansible-playbook deploy_apps_v2.yml
```

First run: the container task is `changed` (the v1 containers had no restart policy, so the module recreates them). No `when`, no skipping.

```bash
ansible-playbook deploy_apps_v2.yml
```

```
worker1 : ok=5  changed=0  failed=0
worker2 : ok=5  changed=0  failed=0
```

`changed=0` – the containers were not touched; `docker ps` shows the uptime growing. **This** is an idempotent deployment.

### Exercise 1 – change a port

1. `host_vars/worker1.yml` → `app_host_port: 8083`
2. `ansible-playbook deploy_apps_v2.yml` → only worker1 `changed=1`
3. Open `http://<WORKER1-PUBLIC-IP>:8083`
4. Set it back to 8081 and run again.

### Exercise 2 – inspect a container

```bash
ansible worker1 -a "docker ps" -b
ansible worker1 -a "docker logs --tail 20 hello-app" -b
ansible worker1 -m shell -a "docker inspect hello-app | grep -A3 PortBindings" -b
```

`docker logs` is the first place to look when an app misbehaves.

### Exercise 3 – troubleshooting

In `host_vars/worker2.yml` break the image name: `traefik/whoamii:latest`. Run the playbook:

- worker2: `fatal` – `pull access denied` / `not found`
- worker1: continues normally – one failed host does not stop the others.

Fix the name and run again → `failed=0`.

### Cleanup (containers only)

```bash
ansible-playbook cleanup_apps.yml
```

The `docker ps -a` output is empty (header only). **Keep the instances** for Module 04.

---

## 5. Common errors

| Error | Cause | Fix |
|---|---|---|
| `Cannot connect to the Docker daemon` | Docker not running | `ansible workers -m service -a "name=docker state=started" -b` |
| `permission denied ... /var/run/docker.sock` (ad-hoc) | `docker` group applies to new sessions only | Use `-b` |
| `pull access denied` / `manifest unknown` | Image name or tag wrong | Check on Docker Hub |
| `port is already allocated` | Another container uses the port | `docker ps`; remove the old container |
| Browser: refused / timeout | SG port missing or container stopped | SG 8081-8085; `docker ps` |
| `couldn't resolve module/action 'community.docker.docker_container'` | Collection not installed | `ansible-galaxy collection install -r requirements.yml` |
| `Error connecting: ... requests` | `python3-requests` missing on the worker | Let the first v2 task run |
| `'app_name' is undefined` | host_vars file name/folder wrong | `host_vars/worker1.yml`; `ansible-inventory --host worker1` |
| `toomanyrequests: You have reached your pull rate limit` | Docker Hub anonymous pull limit | Wait, or `docker login` on the workers |

---

## Checklist

- [ ] Docker installed on both workers by Ansible
- [ ] v1 deployed both apps; second run still `changed=3` – you can explain why
- [ ] v2 with `host_vars`; second run `changed=0`
- [ ] Port exercise changed only worker1
- [ ] Used `docker logs` / `inspect`; fixed a broken image name
- [ ] Containers cleaned up, instances still available

## Practice questions

1. Difference between an image and a container?
2. In `-p 8082:80`, which number is the host port?
3. Why does Version 1 report `changed` on every run?
4. For which host are the variables in `host_vars/worker1.yml` used?
5. What does `docker_container` compare before it decides to recreate a container?
6. Why does an ad-hoc `docker ps` need `-b` right after the playbook?
7. What happens to worker1 when worker2 fails?
8. What would you change to add a third worker that runs hello-app?
9. Why is `--check` mode more useful with Version 2?
10. What does `restart_policy: unless-stopped` do?
