# Lab 13-lifecycle-refactoring – lifecycle, depends_on, moved and removed

Step-by-step guide: [`docs/13-lifecycle-refactoring.md`](../../docs/13-lifecycle-refactoring.md)

## Files

- `buckets.tf`
- `main.tf`
- `outputs.tf`
- `sg.tf`
- `steps/moved.tf.step`
- `steps/removed.tf.step`
- `triggers.tf`

## Before you run

Terraform 1.10+ and AWS CLI configured. Creates S3 buckets, a security group and helper resources (free). Steps 4 and 5 use the files in `steps/`.

## Run

```bash
terraform init
terraform apply
terraform destroy                                   # fails: prevent_destroy
terraform apply -var='sg_description=Web SG version 2' # create_before_destroy
terraform apply -var='app_version=1.1.0'               # replace_triggered_by
# Step 4: rename + cp steps/moved.tf.step moved.tf
# Step 5: delete the logs bucket block + cp steps/removed.tf.step removed.tf
```

## Expected result

The destroy is refused, the new SG is created before the old one is deleted, the rename shows `has moved to`, and the removed bucket stays in S3.

## Cleanup

```bash
# buckets.tf: prevent_destroy = false
terraform destroy
aws s3 rb s3://lc-logs-<suffix> --force   # the bucket released by the removed block
```
