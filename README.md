# eks-infra

Terraform for the `eks-production` EKS cluster in `ap-southeast-1`. Serves https://eks.viutils.com.

Terraform only builds the AWS side and installs Argo CD. Addons and apps are synced from [eks-gitops](https://github.com/lamsut0007/eks-gitops), app code is in [eks-app](https://github.com/lamsut0007/eks-app).

### What it creates
- VPC over 3 AZs, private subnets for nodes (/20 each), DB subnets, single NAT gateway, flow logs.
- EKS 1.37, API auth mode, KMS envelope encryption for Secrets, standard support only (auto-upgrades instead of extended support).
- Managed addons: vpc-cni with prefix delegation (110 pods per node), CoreDNS, kube-proxy, Pod Identity agent, metrics-server.
- System node group on demand for controllers, AMI pinned. App nodes come from Karpenter.
- Karpenter IAM, interruption queue and EventBridge rules.
- ECR repos `eks-app/web`, `eks-app/api`, immutable tags.
- RDS PostgreSQL 18, password managed by RDS in Secrets Manager, 7 day backups, Performance Insights.
- S3 bucket for uploads (presigned URLs, TLS only), SQS queue with DLQ.
- Pod Identity roles: AWS LB Controller, External Secrets, and one role per app ServiceAccount (`api`, `worker`).
- Cloudflare API token in Secrets Manager, synced into the cluster by ESO.
- ACM cert with Cloudflare DNS validation, only when `ingress_controller = "alb"`.
- Argo CD + root Application.

### Directory Structure
```
.
├── bootstrap/          # State bucket + GitHub OIDC roles, run once per account
├── modules/
│   ├── vpc/
│   ├── eks/            # Cluster, node group, Karpenter
│   ├── ecr/
│   ├── data/           # RDS, S3, SQS
│   ├── iam/            # Pod Identity roles, Cloudflare secret
│   ├── acm/            # ALB option only
│   └── argocd/         # Argo CD + root app
├── scripts/
│   ├── bootstrap.sh    # Runs bootstrap/, moves its state to S3
│   ├── github-vars.sh  # Sets CI variables and deploy key from bootstrap outputs
│   └── destroy.sh      # Kill switch
├── backend.tf
├── main.tf
├── outputs.tf
├── terraform.tfvars
└── variables.tf
```

### Options
`terraform.tfvars`

| Variable | Default | |
|---|---|---|
| `ingress_controller` | `traefik` | `traefik`: Gateway API, NLB, Let's Encrypt. `alb`: Ingress on a shared ALB, ACM |
| `enable_karpenter` | `true` | `false` runs apps on the system node group |
| `enable_database` | `true` | `false` drops RDS, api falls back to in-memory |
| `database` | `{}` | `multi_az`, `deletion_protection`, `skip_final_snapshot`, `backup_retention`, `instance_class`. Defaults suit teardown |
| `system_node_group` | 2 × t3.medium on demand | |
| `node_ami_release_version` | `1.37.1-20261119` | Bump together with `nodePool.amiAlias` in eks-gitops |
| `endpoint_public_access_cidrs` | `0.0.0.0/0` | Narrow it when CI runs from fixed IPs |

### CI/CD
`.github/workflows/terraform.yml`
- Pull request: `fmt`, `validate`, `plan`, plan posted as a comment.
- Push to `main`: `plan` only. Nothing gets created by accident.
- Manual run (`Actions > Terraform > Run workflow`):
  - `apply` builds or updates everything.
  - `destroy` tears everything down. Type `eks-production` in the confirm box.

`destroy` deletes the apps and Traefik through Argo CD first, waits for the NLB/ALB and DNS records to go, removes Karpenter nodes, sweeps anything left (load balancers, instances, security groups, Cloudflare records owned by this cluster), then runs `terraform destroy`. Without that order the VPC delete hangs on leftover ENIs and security groups. The bootstrap stack (state bucket, roles) is kept, it costs nothing, and the state bucket has `prevent_destroy`.

AWS access is GitHub OIDC, no access keys in GitHub.

### GitHub Actions
| Name | Type | Value |
|---|---|---|
| `AWS_REGION` | variable | `ap-southeast-1` |
| `AWS_ROLE_ARN` | variable | `eks-github-infra` role from bootstrap |
| `TF_STATE_BUCKET` | variable | `eks-tfstate-<account-id>` |
| `CLUSTER_ADMIN_ARNS` | variable | JSON list of IAM ARNs with cluster-admin |
| `LETSENCRYPT_EMAIL` | variable | optional |
| `CLOUDFLARE_API_TOKEN` | secret | Zone:Read + DNS:Edit on `viutils.com` |

`scripts/github-vars.sh` sets everything except the Cloudflare token.

### New account
```bash
export AWS_ACCESS_KEY_ID=... AWS_SECRET_ACCESS_KEY=...
scripts/bootstrap.sh
scripts/github-vars.sh
```
Then run the workflow with `apply`. Nothing account-specific is committed.

### Local
```bash
terraform init \
  -backend-config="bucket=eks-tfstate-<account-id>" \
  -backend-config="key=eks/terraform.tfstate" \
  -backend-config="region=ap-southeast-1"

export CLOUDFLARE_API_TOKEN=... TF_VAR_cloudflare_api_token=$CLOUDFLARE_API_TOKEN
terraform plan

aws eks update-kubeconfig --name eks-production --region ap-southeast-1
```

### Cost
Roughly $8-9/day while running (EKS control plane, NAT, NLB, RDS micro, 2 on-demand system nodes, 1-2 spot app nodes). Run `destroy` when not needed.
