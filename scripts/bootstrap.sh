#!/usr/bin/env bash
# One-time: state bucket + GitHub OIDC roles, then move bootstrap state into the bucket
set -euo pipefail

cd "$(dirname "$0")/../bootstrap"

REGION="${AWS_REGION:-ap-southeast-1}"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
BUCKET="eks-tfstate-${ACCOUNT_ID}"

# New account: create the GitHub OIDC provider, otherwise reuse it
if aws iam list-open-id-connect-providers --query 'OpenIDConnectProviderList[].Arn' --output text | grep -q token.actions.githubusercontent.com; then
  CREATE_OIDC=false
else
  CREATE_OIDC=true
fi
tf_vars=(-var="region=${REGION}" -var="create_github_oidc_provider=${CREATE_OIDC}")

backend_args=(-backend-config="bucket=${BUCKET}" -backend-config="key=bootstrap/terraform.tfstate" -backend-config="region=${REGION}" -backend-config="use_lockfile=true")

if aws s3api head-bucket --bucket "$BUCKET" 2>/dev/null; then
  terraform init -reconfigure "${backend_args[@]}"
  terraform apply "${tf_vars[@]}"
  terraform output
  echo "Next: scripts/github-vars.sh"
  exit 0
fi

# First run, bucket does not exist yet
cat > local_override.tf <<'EOF'
terraform {
  backend "local" {}
}
EOF
trap 'rm -f local_override.tf' EXIT

terraform init -reconfigure
terraform apply "${tf_vars[@]}"

rm -f local_override.tf
terraform init -migrate-state -force-copy "${backend_args[@]}"
rm -f terraform.tfstate terraform.tfstate.backup

terraform output
echo "Next: scripts/github-vars.sh"
