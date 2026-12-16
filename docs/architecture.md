# Architecture

## Three layers, one direction

```
  Terraform (terraform/)          GitOps repo (gitops/, helm/, platform/)        Clusters
  ----------------------          ---------------------------------------        --------
  network, cluster, node   --->   one file per cluster:                  --->    ArgoCD applies
  pools, identities,       output   identity annotations, registry,      pull      what Git says:
  registry, secret store            secret store, image tag                         - External Secrets
                                                                                    - ClusterSecretStore
                                                                                    - ai-service
```

1. **Terraform** creates the cloud resources. Each cloud module ends with the same outputs.
2. **The cluster file** (`gitops/clusters/<name>.yaml`) is the hand-off. Paste in
   `terraform output -raw gitops_cluster_values`, add the cluster's name and environment, and commit.
3. **ArgoCD** reads every cluster file and creates three applications per cluster. Nothing outside the
   cluster holds credentials to change it.

## The same concept on each cloud

| Concept | GCP | AWS | Azure |
|---|---|---|---|
| Network | VPC, subnet with secondary ranges | VPC, public and private subnets per zone | VNet, node subnet, overlay pod network |
| Outbound traffic | Cloud NAT | NAT gateway (one, or one per zone) | NAT gateway |
| Kubernetes | GKE regional, private nodes, Dataplane V2 | EKS, access entries, KMS-encrypted Secrets | AKS, Entra ID only, Cilium |
| Node pools | general + optional GPU (scales from zero) | general + optional GPU (scales from zero) | system + general + optional GPU (scales from zero) |
| Pod identity, no keys | Workload Identity | EKS Pod Identity | Workload Identity (federated credential) |
| Image registry | Artifact Registry, immutable tags | ECR, immutable tags, scan on push | ACR, kubelet identity pulls |
| Secret store | Secret Manager | Secrets Manager | Key Vault (RBAC, deny by default) |
| State backend and lock | GCS, native lock | S3, `use_lockfile` | Azure Blob, lease lock |
| CI sign-in, no keys | Workload Identity Federation | IAM role for GitHub OIDC | Federated credential for GitHub OIDC |

What changes in Kubernetes per cloud is only metadata on the service account and pod:

| | Service account annotation | Pod label |
|---|---|---|
| GKE | `iam.gke.io/gcp-service-account: <gsa email>` | none |
| EKS | none (association is made in Terraform) | none |
| AKS | `azure.workload.identity/client-id: <client id>` | `azure.workload.identity/use: "true"` |

The Helm chart takes these as values, so the chart itself has no cloud logic.

## How a release reaches production

```
 developer            GitHub Actions                       Git (main)              ArgoCD
 ---------            --------------                       ----------              ------
 pull request  --->   ci.yml: fmt, validate, terraform
                      test, tflint, trivy, render +
                      schema check, unit tests, build
 merge, tag v1.2.0
               --->   release.yml
                      1 build once, push to GHCR
                        (SBOM + provenance)
                      2 copy the same digest to each
                        configured cloud registry (OIDC)
                      3 commit: dev clusters -> 1.2.0  --->  clusters/*-dev.yaml  --->  dev syncs itself
                      4 pull request: prod -> 1.2.0    --->  review and merge     --->  a person presses Sync
```

Rollback is a revert of the cluster file. Because tags are immutable, the reverted tag points at the
exact image that ran before.

## ArgoCD objects

| File | What it does |
|---|---|
| `gitops/bootstrap/projects.yaml` | `platform` project may create cluster-scoped objects; `apps` project is limited to its namespace |
| `gitops/bootstrap/root-app.yaml` | App of apps: manages everything in `gitops/apps` |
| `gitops/apps/external-secrets.yaml` | ApplicationSet: the External Secrets Operator chart on every cluster |
| `gitops/apps/platform-config.yaml` | ApplicationSet: the cloud-specific ClusterSecretStore (`platform/` chart) |
| `gitops/apps/ai-service.yaml` | ApplicationSet: the service, sized by `values-<env>.yaml`, wired by the cluster file |

Each ApplicationSet uses a Git file generator over `gitops/clusters/*.yaml`. A `templatePatch` turns on
automated sync only when the cluster file says `autoSync: true`, which is how dev and prod differ.
Adding a cluster is adding one file.
