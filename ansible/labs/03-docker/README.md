# Lab 03-docker – Docker apps: command + when (v1) vs docker_container (v2)

Step-by-step guide: [`docs/03-docker-deployment.md`](../../docs/03-docker-deployment.md)

## Files

- `ansible.cfg`
- `cleanup_apps.yml`
- `deploy_apps_v1.yml`
- `deploy_apps_v2.yml`
- `host_vars/worker1.yml`
- `host_vars/worker2.yml`
- `inventory.ini`
- `requirements.yml`

## Before you run

`inventory.ini` with your IPs; security group open on 8081-8085; collection `community.docker` (`ansible-galaxy collection install -r requirements.yml`).

## Run

```bash
ansible-playbook deploy_apps_v1.yml       # run twice: always changed
ansible workers -a "docker ps" -b
ansible-playbook deploy_apps_v2.yml       # run twice: second run changed=0
```

## Expected result

hello-app at `http://<WORKER1-PUBLIC-IP>:8081`, whoami-app at `http://<WORKER2-PUBLIC-IP>:8082`.

## Cleanup

```bash
ansible-playbook cleanup_apps.yml
```
