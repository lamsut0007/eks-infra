#!/usr/bin/env bash
# Kill switch: drain what controllers created in AWS/Cloudflare, then terraform destroy
# Usage: scripts/destroy.sh [-auto-approve]  (run after terraform init)
set -euo pipefail

cd "$(dirname "$0")/.."

CLUSTER="${CLUSTER_NAME:-eks-production}"
REGION="${AWS_REGION:-ap-southeast-1}"
ROOT_DOMAIN="${ROOT_DOMAIN:-viutils.com}"

log() { echo "==> $*"; }

wait_for() {
  local desc="$1" check="$2" timeout="${3:-600}" elapsed=0
  until eval "$check"; do
    if (( elapsed >= timeout )); then
      log "timeout waiting for ${desc}, continuing"
      return 0
    fi
    sleep 10
    elapsed=$((elapsed + 10))
  done
  log "${desc}: done"
}

if aws eks describe-cluster --name "$CLUSTER" --region "$REGION" >/dev/null 2>&1; then
  aws eks update-kubeconfig --name "$CLUSTER" --region "$REGION" >/dev/null

  if kubectl get application root -n argocd >/dev/null 2>&1; then
    log "Pause root app so children are not recreated"
    kubectl patch application root -n argocd --type merge -p '{"spec":{"syncPolicy":null}}'

    log "Delete apps and edge, controllers stay up to clean LB and DNS"
    kubectl delete application -n argocd -l eks.viutils.com/tier=apps --wait=true --timeout=5m || true
    kubectl delete application -n argocd -l eks.viutils.com/tier=edge --wait=true --timeout=5m || true

    wait_for "LoadBalancer services gone" \
      '[[ -z "$(kubectl get svc -A -o jsonpath="{.items[?(@.spec.type==\"LoadBalancer\")].metadata.name}")" ]]'
    wait_for "ingresses gone" '[[ -z "$(kubectl get ingress -A -o name 2>/dev/null)" ]]'

    # external-dns syncs every minute, give it one more round
    log "Wait for external-dns to remove records"
    sleep 90
  fi

  if kubectl get crd nodepools.karpenter.sh >/dev/null 2>&1; then
    log "Delete Karpenter NodePools"
    kubectl delete nodepools.karpenter.sh --all --wait=true --timeout=5m || true
    wait_for "Karpenter nodes gone" '[[ -z "$(kubectl get nodes -l karpenter.sh/nodepool -o name)" ]]'
  fi
fi

### Fallback, anything controllers left behind blocks VPC deletion ###
log "Clean leftover load balancers"
for arn in $(aws elbv2 describe-load-balancers --region "$REGION" --query 'LoadBalancers[].LoadBalancerArn' --output text); do
  tag=$(aws elbv2 describe-tags --region "$REGION" --resource-arns "$arn" \
    --query "TagDescriptions[0].Tags[?Key=='elbv2.k8s.aws/cluster'].Value" --output text)
  if [[ "$tag" == "$CLUSTER" ]]; then
    log "delete $arn"
    aws elbv2 delete-load-balancer --region "$REGION" --load-balancer-arn "$arn"
  fi
done

log "Terminate leftover Karpenter instances"
ids=$(aws ec2 describe-instances --region "$REGION" \
  --filters "Name=tag:karpenter.sh/nodepool,Values=*" "Name=tag-key,Values=kubernetes.io/cluster/${CLUSTER}" \
            "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --query 'Reservations[].Instances[].InstanceId' --output text)
if [[ -n "$ids" ]]; then
  aws ec2 terminate-instances --region "$REGION" --instance-ids $ids >/dev/null
  aws ec2 wait instance-terminated --region "$REGION" --instance-ids $ids
fi

# external-dns may have died before deleting its records. Best effort, never blocks the destroy
clean_cloudflare() {
  local zone_id owned txt name id
  cf() { curl -sf -H "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" "https://api.cloudflare.com/client/v4/$1" "${@:2}"; }

  zone_id=$(cf "zones?name=${ROOT_DOMAIN}" | jq -r '.result[0].id // empty')
  [[ -n "$zone_id" ]] || return 0

  owned=$(cf "zones/${zone_id}/dns_records?type=TXT&per_page=500" \
    | jq -r --arg o "external-dns/owner=${CLUSTER}" '.result[] | select(.content | contains($o)) | .name' | sort -u)

  for txt in $owned; do
    # Registry TXT is <type>-<name>, e.g. cname-eks.viutils.com for eks.viutils.com
    case "$txt" in
      a-*) name="${txt#a-}" ;;
      aaaa-*) name="${txt#aaaa-}" ;;
      cname-*) name="${txt#cname-}" ;;
      *) name="$txt" ;;
    esac
    for id in $(cf "zones/${zone_id}/dns_records?name=${name}" | jq -r '.result[].id') \
              $(cf "zones/${zone_id}/dns_records?name=${txt}&type=TXT" | jq -r '.result[].id'); do
      log "delete Cloudflare record ${id} (${name})"
      cf "zones/${zone_id}/dns_records/${id}" -X DELETE >/dev/null
    done
  done
}

if [[ -n "${CLOUDFLARE_API_TOKEN:-}" ]]; then
  log "Clean leftover Cloudflare records owned by ${CLUSTER}"
  clean_cloudflare || log "Cloudflare cleanup failed, check the zone by hand"
fi

log "Clean leftover controller security groups"
for sg in $(aws ec2 describe-security-groups --region "$REGION" \
  --filters "Name=tag:elbv2.k8s.aws/cluster,Values=${CLUSTER}" --query 'SecurityGroups[].GroupId' --output text); do
  aws ec2 delete-security-group --region "$REGION" --group-id "$sg" || { sleep 30; aws ec2 delete-security-group --region "$REGION" --group-id "$sg" || true; }
done

log "terraform destroy"
terraform destroy "$@"
