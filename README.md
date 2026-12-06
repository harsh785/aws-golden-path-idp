# AWS Golden Path IDP

A self-service internal developer platform for shipping workloads to Amazon EKS, with a local Kubernetes workflow on kind.

The repository includes a local kind workflow and a reusable OpenTofu VPC module. The EKS module, environment roots, platform controllers, and sample service are planned.

## Local quick start

On macOS, install Git, Make, kind, and kubectl. Start Docker Desktop or OrbStack and confirm that `docker info` can reach its Docker engine.

```sh
make help
make test
make up
kubectl --kubeconfig .local/kubeconfig get nodes
make down
```

`make up` creates the `aws-golden-path-idp` kind cluster or refreshes its kubeconfig if the cluster already exists. It keeps cluster access in the git-ignored `.local/kubeconfig`, so you can target the lab explicitly from kubectl. `make down` deletes the named cluster and its workloads. The local workflow creates no AWS resources.

## Repository layout

| Path | Purpose |
| --- | --- |
| `infra/opentofu/` | VPC module and mocked topology tests. EKS and dev/prod roots are planned. |
| `platform/` | Argo CD GitOps, External Secrets Operator, Argo Rollouts, and Crossplane |
| `apps/sample-service/` | Kustomize base with local-kind, dev, and prod overlays |
| `docs/adr/` | Architecture decisions and their trade-offs |
| `.github/workflows/` | CI linting, validation, and policy checks |

## OpenTofu VPC module

The [VPC module](infra/opentofu/modules/vpc) creates IPv4 public and private subnet pairs across at least two Availability Zones. It enables VPC DNS, tags subnets for EKS load balancer discovery, and disables automatic public IPv4 assignment on both subnet tiers. The caller configures the AWS provider and region. OpenTofu 1.13+ and the AWS provider 6.x are required.

For a caller under `infra/opentofu/environments/<environment>`:

```hcl
module "vpc" {
  source   = "../../modules/vpc"
  name     = "golden-path-example"
  vpc_cidr = "10.42.0.0/16"
  az_slots = {
    us-east-1a = 0
    us-east-1b = 1
  }
  nat_mode = "none"
}
```

Choose AZ names in the caller's AWS region and keep each assigned slot stable. The module adds four subnet bits to the VPC prefix. Public slots use indexes 0–7 and private slots use indexes 8–15. A /16 VPC yields /20 subnets. Changing an assigned slot replaces both subnets in that AZ.

| NAT mode | Private IPv4 egress |
| --- | --- |
| `none` (default) | Private route tables omit an internet default route. Workloads that need AWS services require another path, such as VPC endpoints. |
| `single` | All private subnets share one zonal NAT gateway in the first AZ by name. This saves gateway cost and introduces cross-AZ traffic and a shared failure point. |
| `per_az` | Each private subnet uses a NAT gateway in its own AZ. This avoids a shared gateway and incurs NAT gateway and Elastic IP charges per zone. |

Public subnets have a default route through the internet gateway in every mode. The module returns the VPC ID and maps of public subnet IDs, private subnet IDs, and private route table IDs keyed by AZ.

Run the module's mocked plans from the repository root. Initialization downloads the AWS provider and writes a local module lock file. The tests require no AWS credentials and make no AWS API calls.

```sh
tofu fmt -check -recursive infra/opentofu/modules/vpc
tofu -chdir=infra/opentofu/modules/vpc init -backend=false -input=false
tofu -chdir=infra/opentofu/modules/vpc validate
tofu -chdir=infra/opentofu/modules/vpc test
```
