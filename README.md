# IBM Cloud ROKS CI/CD with Tekton and Argo CD

A GitOps delivery pipeline for IBM Cloud Red Hat OpenShift (ROKS): a `git push` builds a container image with Tekton, pins it by digest in a GitOps repository, and Argo CD reconciles the cluster to that desired state.

![Pipeline architecture](docs/images/architecture.png)

This is a sanitized reference implementation distilled from a delivered enterprise programme. No client identifiers, internal Git URLs, registry namespaces, cluster domains or credentials are included. See [docs/SANITIZATION.md](docs/SANITIZATION.md).

## What this demonstrates

- **CI on managed OpenShift**: Tekton `git-clone` and `buildah` tasks, no Docker daemon, no cluster-admin.
- **Immutable deployments**: the image is pinned by digest, not by a mutable `latest` tag.
- **Pull-based CD**: Argo CD watches the GitOps repository; the cluster never receives a push credential.
- **Least privilege**: a namespace-scoped service account, registry pull secret and Git basic-auth secret.
- **Operational handover**: bootstrap script, verification script, rollback procedure and troubleshooting table.

## Pipeline at a glance

| Stage | Tool | Result |
|---|---|---|
| Trigger | `PipelineRun` (manual or webhook) | Run starts for a commit |
| Clone | Tekton `git-clone` | Application source in a workspace |
| Build | Tekton `buildah` | OCI image pushed to IBM Cloud Container Registry |
| Pin | Custom Tekton task | `values.yaml` updated with `repository + @sha256:...` |
| Reconcile | Argo CD | ROKS namespace matches Git, drift corrected |

The pipeline deliberately **does not** hold a kubeconfig. Argo CD runs inside the cluster and pulls the desired state; that is the only component with cluster write access.

## Repository layout

```text
manifests/tekton/       namespace, service account, PVC, task, pipeline, run
manifests/argocd/       AppProject, Application, repository secret example
examples/app/           minimal containerized app used by the demo
examples/gitops/        Helm chart whose values.yaml is updated by CI
scripts/                bootstrap and verification helpers
docs/                   case study, architecture, pipeline design, runbook
docs/images/            architecture diagram
.github/workflows/      YAML and shell linting
```

## Quick start

Prerequisites: a ROKS cluster with **OpenShift Pipelines** and **OpenShift GitOps** installed, plus `oc` and `tkn` logged in.

```bash
export NAMESPACE=demo-cicd
export ICR_SERVER=us.icr.io
export ICR_NAMESPACE=example-ns
export ICR_APIKEY='...'          # IAM API key with push access to the namespace
export GIT_USERNAME='git-bot'
export GIT_TOKEN='...'           # fine-grained token, repository write only

./scripts/bootstrap.sh
oc apply -f manifests/tekton/05-pipelinerun.yaml
tkn pipelinerun logs -f -n "$NAMESPACE" --last
./scripts/verify.sh
```

Secrets are created from environment variables and never written to Git. `bootstrap.sh` is idempotent for the namespace, secrets and manifests.

## Security model

| Control | Implementation |
|---|---|
| No kubeconfig in CI | Tekton builds and pushes; Argo CD pulls manifests from inside the cluster |
| Immutable image | `values.yaml` stores `repository@sha256:...`; tags are not used at deploy time |
| Least privilege | `tekton-builder` service account in one namespace; registry and Git secrets scoped to it |
| TLS verification | `SSL_VERIFY=true` and `TLSVERIFY=true`; no `curl -k` in the delivered path |
| Secret handling | Kubernetes Secrets created from environment variables; no secret in a manifest or log |
| Supply chain | Buildah OCI format; digest captured from the build result and committed |

## Hardening compared with the lab version

The original lab kit disabled TLS verification, used `curl -k`, relied on mutable tags and contained a plaintext IAM API key in a notes file. This repository:

1. enables TLS verification for Git and registry operations;
2. pins the image by digest;
3. removes the API-triggered Argo sync task from the default path (Argo auto-sync is sufficient);
4. keeps every credential out of Git and documents rotation.

## Case study and services

- [Case study](docs/CASE_STUDY.md): context, constraints, role and outcomes.
- [Architecture](docs/ARCHITECTURE.md): components, trust boundaries and failure modes.
- [Pipeline design](docs/PIPELINE.md): parameters, digest logic and Argo CD policy.
- [Runbook](docs/RUNBOOK.md): build, verify, roll back.
- [Services](docs/SERVICES.md): remote engagements for GitOps and platform delivery.

Contact: **sun_liguo@aliyun.com** · [GitHub](https://github.com/sundlslg)

## License

MIT — see [LICENSE](LICENSE).
