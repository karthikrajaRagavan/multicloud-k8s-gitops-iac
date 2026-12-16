# Design choices and trade-offs

## One module per cloud, one shared output contract

There is no single "cloud-agnostic" Terraform module. The clouds differ in ways that matter: EKS needs
public and private subnets and IAM roles for nodes, AKS needs a system pool and federated credentials,
GKE needs secondary ranges. A module that hid this would either leak or limit each cloud.

Instead each module is written idiomatically for its cloud and ends with the same outputs
(`registry_url`, `service_account_annotations`, `pod_labels`, `secret_store_provider`). The GitOps layer
consumes only those, so it does not know or care which cloud a cluster runs on.

## Private by default

- Nodes have no public IPs. Outbound traffic goes through NAT; Google APIs are reached privately on GCP.
- The Kubernetes API is private, or public but limited to listed networks. The AWS module refuses a
  public endpoint without an allow list (a variable validation, covered by a test).
- Key Vault denies all networks except the cluster's NAT IP and listed admin ranges. A private endpoint
  for Key Vault, Secret Manager and Secrets Manager is stricter and is the next step for production.

## No long-lived keys anywhere

- **Pods:** GKE Workload Identity, EKS Pod Identity and AKS Workload Identity all hand pods
  short-lived tokens tied to a Kubernetes service account. No key file or access key exists to leak.
- **EKS Pod Identity over IRSA:** no OIDC provider to manage per cluster and no annotation on the
  service account; the association lives in Terraform next to the role. IRSA still works if you need
  it on older clusters.
- **GKE:** a Google service account per workload, bound with `roles/iam.workloadIdentityUser`. Granting
  roles directly to the Kubernetes principal is also possible and removes the service account; the
  service account keeps the annotation explicit and the IAM audit trail readable.
- **CI:** GitHub Actions signs in to each cloud with OpenID Connect. The cloud trusts tokens for this
  repository (and, with GitHub environments, for one environment), so nothing is stored in GitHub.
- **AKS nodes** pull images with their own user-assigned kubelet identity that has only `AcrPull`.

## Secrets stay out of Terraform state

Terraform creates the secret containers and the permissions, never the values. Values are added with
the cloud CLI or console. External Secrets Operator syncs them into Kubernetes Secrets.

One `ClusterSecretStore` per cluster, authenticated as the operator's own identity, is simple and
uniform across clouds. The trade-off is that the operator can read every platform secret. A
per-namespace `SecretStore` that authenticates as each app's own service account is stricter and is the
better fit when teams must not see each other's secrets.

## GitOps pull over CI push

CI never holds cluster credentials. ArgoCD inside the platform pulls from Git, so:

- the only way to change a cluster is a commit, and the commit history is the audit log;
- drift (a manual `kubectl edit`) is reverted by self-heal on dev and shown as OutOfSync on prod;
- prod waits for a person: automated sync is off, and the image bump arrives as a pull request.

The cost is one more system to run (ArgoCD) and a short delay between merge and sync.

## Build once, promote the same image

The release builds one image, pushes it with an SBOM and provenance, and copies the same digest to each
cloud registry. Dev and prod run byte-identical images; only the cluster file changes. Registries use
immutable tags, so a tag can never be repointed and a rollback is exact.

## GPU nodes

GPU pools are optional, scale from zero and carry the `nvidia.com/gpu=present:NoSchedule` taint in all
three clouds. Ordinary pods never land on them; the chart adds the matching toleration and the GPU
limit only when `gpu.enabled` is true. GPU availability differs by zone and needs quota, so the GKE
module lets you pin GPU zones. Put model serving there, not general services.

## State and blast radius

One state per stack and environment (for example `aws/prod`), in a remote backend with native locking:
GCS locks natively, S3 uses `use_lockfile` (no DynamoDB table), Azure Blob uses a lease. Backend
settings are passed at `init` time, so the same code serves dev and prod. A mistake in dev cannot touch
prod state.

## Cost levers (no figures; they depend on region, size and usage)

- One NAT gateway in dev, one per zone in prod (AWS), traded against zone-outage resilience.
- EKS `upgrade_policy` set to standard support, so an outdated cluster is upgraded rather than billed
  for extended support.
- AKS Free control plane tier in dev, Standard (with uptime SLA) in prod.
- GPU pools at zero nodes until a GPU pod is scheduled.
- No CPU limits on the service, to avoid throttling; requests drive scheduling and autoscaling.
- Registry cleanup policies remove untagged images and keep the most recent twenty.

## What I would add next

- Admission policy (Kyverno or Gatekeeper) to enforce non-root, resource requests and signed images.
- Image signing with cosign in the release, verified at admission.
- Private endpoints for the secret stores and registries.
- Node autoscaling with Karpenter on EKS and Node Auto Provisioning on AKS.
- An observability stack (Prometheus metrics, SLO alerts) delivered by the same ApplicationSets.
