# Case study: CI/CD on IBM Cloud ROKS

**Client**: an enterprise application delivery programme (client withheld under NDA).
**Role**: CI/CD workstream lead.
**Platform**: IBM Cloud ROKS (managed OpenShift), OpenShift Pipelines (Tekton), OpenShift GitOps (Argo CD).
**Scope**: pipeline design, Tekton tasks, Argo CD application, secrets and RBAC model, runbook and handover.

## Context

An application team was deploying a containerized service to a managed OpenShift cluster by hand: build on a workstation, push an image, edit a deployment, run `oc apply`. Releases depended on one engineer, the cluster drifted from Git, and auditors could not reconstruct which image was running.

The platform team required a repeatable path that did not give CI cluster-admin rights and did not store a kubeconfig in a pipeline. The cluster was managed, the registry was IBM Cloud Container Registry, and the source lived in an internal Git service.

## Constraints

| Constraint | Implication |
|---|---|
| Managed OpenShift, no cluster-admin for the application team | Namespace-scoped service accounts and RBAC only |
| Private registry | `imagePullSecret` on the service account and the application namespace |
| Internal Git with basic-auth tokens | Two separate credentials: CI write, Argo CD read |
| Auditability | Every deployment traceable to a Git commit and an image digest |
| Minimal tooling | Tekton and Argo CD already available; no new platform component |
| No long-lived cluster credential in CI | Pull-based Argo CD instead of `kubectl apply` from the pipeline |

## What I built

| Area | Delivered |
|---|---|
| Tekton pipeline | `git-clone` → `buildah` → custom task that updates the GitOps repository |
| Manifest update | Clone deployment repo, replace image with `repository@sha256:...`, commit with `[skip ci]`, push |
| Argo CD | `AppProject` and `Application` with automated sync, prune, self-heal and bounded retry |
| Identity | `tekton-builder` service account, registry pull secret, Git basic-auth secret |
| Storage | PVC for the Tekton workspace |
| Operations | Bootstrap script, verification script, rollback and troubleshooting runbook |
| Handover | Architecture, parameter reference, secret rotation and known limitations |

## Outcomes

- **One release path**: a pipeline run produces a new digest and a Git commit; no manual `kubectl` step.
- **Immutable deployment**: the running pod is traceable to a digest, not to a mutable tag.
- **Drift correction**: Argo CD reconciles manual changes back to Git (self-heal) and removes resources no longer declared (prune).
- **Least privilege**: CI can push images and write one Git repository; it cannot read the cluster API.
- **Repeatable onboarding**: the same task and application definitions work for a second service by changing parameters and the application name.

## What I would improve next

1. Add Tekton Triggers and a Git webhook so a push starts the pipeline without a manual `PipelineRun`.
2. Add Trivy or the registry's vulnerability advisor as a gate before the manifest update.
3. Add a promotion pipeline (dev → staging → prod) with an approval task and separate Argo CD applications.
4. Cache Maven/npm dependencies on the PVC; it is the largest remaining build-time cost.
5. Replace the `sed`-based values update with a typed patch (`yq`) once the chart schema is stable.

## Confidentiality

No client documents, code, identifiers, internal URLs, registry namespaces, cluster domains or credentials are reproduced. The pipeline and manifests in this repository were rewritten and use example values. See [SANITIZATION.md](SANITIZATION.md).
