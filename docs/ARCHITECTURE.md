# Architecture

## Components

| Component | Role | Runs in |
|---|---|---|
| Tekton Pipelines | Executes clone, build and manifest update tasks | `demo-cicd` namespace |
| `buildah` task | Builds an OCI image without a Docker daemon | Tekton pod |
| IBM Cloud Container Registry | Stores the image by digest | IBM Cloud |
| GitOps repository | Desired state: chart plus `values.yaml` | External Git |
| Argo CD | Watches Git and reconciles the cluster | `openshift-gitops` namespace |
| ROKS namespace | Runtime workloads | `demo-cicd` |
| OpenShift Route | TLS ingress to the service | Cluster |

## Flow

```mermaid
sequenceDiagram
  participant Dev as Developer
  participant T as Tekton
  participant R as Container registry
  participant G as GitOps repo
  participant A as Argo CD
  participant K as ROKS namespace

  Dev->>T: PipelineRun (manual or webhook)
  T->>T: git-clone and buildah build
  T->>R: push image
  R-->>T: image digest
  T->>G: commit values.yaml with repo@sha256
  A->>G: poll every 3 minutes or receive webhook
  A->>K: apply manifests
  K-->>Dev: new pods running the digest
```

The important property is direction: **CI writes to Git, Argo CD reads from Git and writes to the cluster**. CI never authenticates to the Kubernetes API.

## Trust boundaries

| Boundary | Credential | Scope |
|---|---|---|
| Tekton → Git | Basic-auth token | Write to the GitOps repository only |
| Tekton → registry | IAM API key | Push to one registry namespace |
| Argo CD → Git | Deploy key or token | Read-only on the GitOps repository |
| Argo CD → cluster | In-cluster service account | One namespace (via AppProject) |
| Pods → registry | `imagePullSecret` | Pull from the same namespace |

## Sync model

Argo CD is configured with:

- `automated.prune: true` — resources removed from Git are removed from the cluster.
- `automated.selfHeal: true` — manual drift is reverted.
- `retry` with exponential backoff — transient API errors do not require a manual sync.
- `ApplyOutOfSyncOnly=true` — only changed resources are applied.

The namespace is created by the bootstrap step; the AppProject does not permit cluster-scope resources. The default poll interval is three minutes. A Git webhook can shorten this; the pipeline does not call the Argo CD API.

## Failure modes

| Failure | Behaviour | Recovery |
|---|---|---|
| Build fails | No commit to GitOps repo; cluster unchanged | Fix code, rerun pipeline |
| Registry push fails | Task fails before digest is produced | Check API key and namespace quota |
| Manifest update fails | Pipeline fails; previous desired state remains | Rerun after fixing Git credentials |
| Argo CD cannot read Git | Application reports `Unknown` / sync error | Check repository secret and network |
| Bad image passes build | Pods crash-loop after sync | `git revert` the values commit or `argocd app rollback` |
| Cluster drift | Argo CD self-heals to Git | Confirm the change belongs in Git |

## Why pull-based

A push-based pipeline needs a cluster credential that can deploy. On a managed cluster that credential is powerful and long-lived, and every CI agent becomes an attack path. Pull-based CD keeps the cluster credential inside the cluster and makes Git the only interface between CI and runtime.
