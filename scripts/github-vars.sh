#!/usr/bin/env bash
# Point both repos' CI at the AWS account from bootstrap. Re-run after switching accounts.
set -euo pipefail

cd "$(dirname "$0")/../bootstrap"

OWNER="${GITHUB_OWNER:-lamsut0007}"
REGION="${AWS_REGION:-ap-southeast-1}"

infra_role=$(terraform output -json github_role_arns | jq -r .infra)
app_role=$(terraform output -json github_role_arns | jq -r .app)
bucket=$(terraform output -raw state_bucket)

# Whoever runs this gets cluster-admin, assumed roles are mapped back to the role ARN
caller=$(aws sts get-caller-identity --query Arn --output text)
if [[ "$caller" == *":assumed-role/"* ]]; then
  caller=$(echo "$caller" | sed -E 's#arn:aws:sts::([0-9]+):assumed-role/([^/]+)/.*#arn:aws:iam::\1:role/\2#')
fi

echo "==> ${OWNER}/eks-infra"
gh variable set AWS_REGION -R "${OWNER}/eks-infra" -b "$REGION"
gh variable set AWS_ROLE_ARN -R "${OWNER}/eks-infra" -b "$infra_role"
gh variable set TF_STATE_BUCKET -R "${OWNER}/eks-infra" -b "$bucket"
gh variable set CLUSTER_ADMIN_ARNS -R "${OWNER}/eks-infra" -b "[\"${caller}\"]"
gh api -X PUT "repos/${OWNER}/eks-infra/environments/production" >/dev/null

echo "==> ${OWNER}/eks-app"
gh variable set AWS_REGION -R "${OWNER}/eks-app" -b "$REGION"
gh variable set AWS_ROLE_ARN -R "${OWNER}/eks-app" -b "$app_role"

# Deploy key so eks-app CI can push image tags to eks-gitops, account independent
if ! gh secret list -R "${OWNER}/eks-app" | grep -q GITOPS_DEPLOY_KEY; then
  echo "==> GitOps deploy key"
  tmp=$(mktemp -d)
  ssh-keygen -t ed25519 -N "" -C "eks-app-ci" -f "$tmp/key" >/dev/null
  gh repo deploy-key add "$tmp/key.pub" -R "${OWNER}/eks-gitops" --allow-write -t "eks-app CI"
  gh secret set GITOPS_DEPLOY_KEY -R "${OWNER}/eks-app" < "$tmp/key"
  rm -rf "$tmp"
fi

if ! gh secret list -R "${OWNER}/eks-infra" | grep -q CLOUDFLARE_API_TOKEN; then
  echo "!! Missing secret CLOUDFLARE_API_TOKEN on ${OWNER}/eks-infra:"
  echo "   gh secret set CLOUDFLARE_API_TOKEN -R ${OWNER}/eks-infra"
fi

echo "Done"
