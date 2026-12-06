# AWS Golden Path IDP

A self-service internal developer platform for shipping workloads to Amazon EKS, with a local Kubernetes workflow on kind.

The repository includes a local cluster workflow using kind defaults. The AWS infrastructure, platform controllers, and sample service are planned.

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

## Planned repository layout

| Path | Purpose |
| --- | --- |
| `infra/opentofu/` | Reusable VPC and EKS modules with dev and prod environments |
| `platform/` | Argo CD GitOps, External Secrets Operator, Argo Rollouts, and Crossplane |
| `apps/sample-service/` | Kustomize base with local-kind, dev, and prod overlays |
| `docs/adr/` | Architecture decisions and their trade-offs |
| `.github/workflows/` | CI linting, validation, and policy checks |
