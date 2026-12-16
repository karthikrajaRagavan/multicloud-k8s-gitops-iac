# multicloud-k8s-gitops-iac

Infrastructure as code for running the same AI service on Kubernetes in Google Cloud, AWS and Azure.
Terraform builds the platform on each cloud, one Helm chart describes the service, ArgoCD deploys it
from Git, and GitHub Actions (or Jenkins) validates every change and releases images without storing a
single cloud key.

The point of the repository is the pattern: the clouds differ underneath, but the platform exposes the
same contract on all three, so everything above Terraform is identical.

| Concept | GCP | AWS | Azure |
|---|---|---|---|
| Kubernetes | GKE (private, regional) | EKS (private API, KMS) | AKS (Entra ID, Cilium) |
| Pod identity, no keys | Workload Identity | EKS Pod Identity | Workload Identity |
| Registry | Artifact Registry | ECR | ACR |
| Secrets | Secret Manager | Secrets Manager | Key Vault |
| Terraform state lock | GCS native | S3 `use_lockfile` | Blob lease |
| CI sign-in | OIDC federation | OIDC role | OIDC federated credential |

## Architecture

```
 terraform/live/<cloud>  -->  gitops/clusters/<cluster>.yaml  -->  ArgoCD ApplicationSets  -->  GKE / EKS / AKS
 (network, cluster,           (identity annotations, registry,     (external-secrets,           (pods get cloud
  identities, registry,        secret store, image tag)             platform-config,             identity, secrets
  secret store)                                                     ai-service)                  from the store)

 pull request -> ci.yml (validate everything)      tag v1.2.0 -> release.yml (build once, promote)
```

More detail, including the release flow and the per-cloud mapping: [docs/architecture.md](docs/architecture.md).

## Layout

```
terraform/
  modules/gcp-platform     VPC, Cloud NAT, private GKE, node pools (GPU optional), Workload Identity,
                           Artifact Registry, Secret Manager; offline tests in tests/
  modules/aws-platform     VPC, NAT, EKS with access entries, node groups (GPU optional), Pod Identity,
                           ECR, Secrets Manager; offline tests in tests/
  modules/azure-platform   VNet, NAT gateway, AKS with Entra ID, node pools (GPU optional),
                           Workload Identity, ACR, Key Vault; offline tests in tests/
  live/{gcp,aws,azure}     one root per cloud; dev and prod differ only in tfvars and backend config
helm/ai-service            Deployment, Service, ServiceAccount, HPA, PDB, NetworkPolicy, ExternalSecret,
                           values schema, dev and prod values
platform/                  chart for the cloud-specific ClusterSecretStore
gitops/
  bootstrap/               ArgoCD projects (least privilege) and the root app
  apps/                    ApplicationSets: external-secrets, platform-config, ai-service
  clusters/                one file per cluster: gcp-dev, gcp-prod, aws-dev, azure-dev
app/                       small stand-in service (standard library only) with tests and Dockerfile
scripts/check-manifests.sh render every chart per cluster and validate against Kubernetes and CRD schemas
.github/workflows/         ci.yml, release.yml, terraform-plan.yml
Jenkinsfile                the same checks for Jenkins
Makefile                   the same checks locally, all in pinned containers
```

## Quick start

Run every check locally. The only requirement is Docker:

```
make ci
```

That runs `terraform fmt`, `terraform validate` and `terraform test` for each cloud, TFLint with the
Google, AWS and Azure rulesets, the manifest render and schema check, a Trivy misconfiguration scan,
the app's unit tests and the image build.

To build a real environment (not done in this repository, see below):

```
cd terraform/live/gcp
cp dev.tfvars.example dev.tfvars            # set your project and allowed networks
cp dev.tfbackend.example dev.tfbackend      # set your state bucket
terraform init -backend-config=dev.tfbackend
terraform apply -var-file=dev.tfvars
terraform output -raw gitops_cluster_values # paste into gitops/clusters/gcp-dev.yaml
```

Then install ArgoCD on the management cluster, register each cluster under its file name
(`argocd cluster add <context> --name gcp-dev`) and apply the bootstrap once:

```
kubectl apply -n argocd -f gitops/bootstrap/
```

## Design choices

- **One idiomatic module per cloud with a shared output contract**, instead of one abstraction that
  hides real differences.
- **Private by default:** private nodes, NAT egress, private or allow-listed API endpoints, Key Vault
  closed to everything but the cluster.
- **No long-lived keys:** workload identity for pods on all three clouds, OIDC federation for CI.
- **Secrets never in Terraform state:** Terraform creates empty secrets and permissions; External
  Secrets Operator syncs values into the cluster.
- **GitOps pull, not CI push:** CI has no cluster credentials. Dev syncs itself; prod changes arrive as
  a pull request and a person syncs them.
- **Build once, promote the same digest** with immutable tags, SBOM and provenance.
- **Supply chain:** every GitHub Action is pinned to a commit SHA; tool and provider versions are pinned.

The trade-offs behind each one: [docs/design-choices.md](docs/design-choices.md).

## What was tested

Run locally on 2026-12-16 with Terraform 1.17.3 (providers google 8.12.0, aws 6.75.0, azurerm 5.16.0),
Helm 3.21.0 and 4.3.3, TFLint 0.66.0, kubeconform 0.8.0, Trivy 0.77.0 and actionlint 1.7.12:

- `terraform fmt -check` and `terraform validate` pass for all three live roots, with no warnings.
- `terraform test` passes for all three modules (8 runs) using mocked providers. The tests check real
  module logic offline: GPU pools off by default and scaling from zero when on, private nodes and API,
  identity bindings for the exact service account, External Secrets permissions, Key Vault network
  rules, one or three NAT gateways, and that invalid names and an unrestricted public endpoint are
  rejected.
- TFLint with the Google, AWS and Azure rulesets reports no issues.
- Trivy finds no HIGH or CRITICAL misconfigurations. It found one (Key Vault open to all networks),
  which was fixed in the module rather than ignored. Trivy skips the small `platform` chart because it
  needs per-cluster values to render; the manifest check renders and validates it for every cluster.
- `helm lint` passes, and the values schema rejects bad input such as a numeric image tag.
- Every chart, rendered for each of the four cluster files exactly as the ApplicationSets compose them,
  plus the ArgoCD objects, validates against the Kubernetes and CRD schemas (35 objects, 0 invalid).
- The app's 5 unit tests pass. The image builds, runs as a non-root user on a read-only filesystem,
  reports not ready until its API key is present, and shuts down cleanly on SIGTERM.
- `actionlint` passes for all three workflows, and `shellcheck` passes for the script.

## What was not tested

- **Nothing here has been applied to a real cloud account.** No cluster, network or IAM resource was
  created, and `terraform plan` was not run against any provider. The tests use mocked providers, so
  they prove the logic and wiring, not that a cloud accepts every setting (for example quota, regional
  GPU availability or organization policies).
- ArgoCD was not run. The ApplicationSet files pass schema validation, but their Go templates and
  `templatePatch` logic have not been exercised by a live ArgoCD.
- `release.yml` and `terraform-plan.yml` have not run: one needs a version tag, the other needs cloud
  OIDC trust that this repository does not have. The cloud steps are switched off until the repository
  variables exist.
- The Jenkinsfile has not been run on a Jenkins server.

## License

MIT. See [LICENSE](LICENSE).
