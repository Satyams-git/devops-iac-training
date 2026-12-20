# Lab 05-advanced – Error handling, includes, delegation, facts, rolling changes

Step-by-step guide: [`docs/05-advanced-playbooks.md`](../../docs/05-advanced-playbooks.md)

## Files

- `ansible.cfg`
- `cleanup.yml`
- `delegation.yml`
- `error_handling.yml`
- `facts_lookups.yml`
- `files/app.fact`
- `includes.yml`
- `inventory.ini`
- `rolling.yml`
- `site.yml`
- `tasks/create_user.yml`
- `tasks/debian.yml`
- `tasks/redhat.yml`
- `tasks/remove_users.yml`

## Before you run

The workers from Module 00 (or recreate them with `00-lab-setup-terraform`). Copy your inventory: `cp ../01-basics/inventory.ini .`

## Run

```bash
ansible-playbook error_handling.yml      # fatal + rescued=1 is expected
ansible-playbook includes.yml --skip-tags cleanup
ansible-playbook includes.yml --tags cleanup
ansible-playbook delegation.yml && cat /tmp/fleet-report.txt
ansible-playbook facts_lookups.yml
ansible-playbook rolling.yml             # one worker per batch
ansible-playbook site.yml                # all parts
```

## Expected result

`rescued=1` in Part 1, OS-specific task file chosen in Part 2, tasks shown as `worker1 -> localhost` in Part 3, the custom fact under `ansible_local` in Part 4, and two batches in Part 5.

## Cleanup

```bash
ansible-playbook cleanup.yml
```
