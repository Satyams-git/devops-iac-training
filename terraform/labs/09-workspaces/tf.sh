#!/bin/bash
# Usage: ./tf.sh <dev|stage|prod> <plan|apply|destroy>
# Selects the workspace AND the tfvars file of the same environment,
# so the two can never be mixed up.
set -euo pipefail

ENV="${1:-}"
CMD="${2:-}"

if [[ ! "$ENV" =~ ^(dev|stage|prod)$ ]] || [[ ! "$CMD" =~ ^(plan|apply|destroy)$ ]]; then
  echo "Usage: ./tf.sh <dev|stage|prod> <plan|apply|destroy>"
  exit 1
fi

terraform workspace select "$ENV"
echo ">>> Workspace: $(terraform workspace show) | tfvars: environments/$ENV.tfvars"

if [ "$CMD" = "destroy" ] && [ "$ENV" = "prod" ]; then
  read -r -p "You are about to destroy PROD. Type 'prod' to confirm: " answer
  [ "$answer" = "prod" ] || { echo "Cancelled."; exit 1; }
fi

terraform "$CMD" -var-file="environments/$ENV.tfvars"
