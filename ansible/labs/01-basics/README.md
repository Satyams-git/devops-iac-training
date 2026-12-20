# Lab 01-basics – Inventory, ping and ad-hoc commands

Step-by-step guide: [`docs/01-ansible-basics.md`](../../docs/01-ansible-basics.md)

## Files

- `inventory.ini`

## Before you run

The lab from Module 00. Run everything **on the master**.

## Run

```bash
vim inventory.ini          # put in the workers' private IPs
for d in ../02-playbooks ../03-docker ../04-roles-vault; do cp inventory.ini $d/; done
ansible-inventory -i inventory.ini --graph
ansible -i inventory.ini workers -m ping
ansible -i inventory.ini workers -a "uptime"
ansible -i inventory.ini workers -m apt -a "name=tree state=present update_cache=true" -b
```

## Expected result

`pong` from worker1 and worker2.

## Cleanup


Nothing to clean up – keep the instances for the next modules.

