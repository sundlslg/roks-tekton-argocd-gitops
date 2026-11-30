# Pipeline design

## Parameters

| Parameter | Default | Purpose |
|---|---|---|
| `app-repo-url` | example app repository | Source code |
| `app-revision` | `main` | Branch or commit to build |
| `image-repo` | `us.icr.io/example-ns/hello-app` | Registry repository, without tag |
| `image-tag` | `1.0.0` | Human-readable tag for the build |
| `deployment-repo-url` | example GitOps repository | Repository holding the chart |
| `deployment-revision` | `main` | Branch to update |
| `helm-values-path` | `chart/values.yaml` | File updated by CI |
| `git-user-email` | `tekton@example.com` | Commit identity |
| `git-user-name` | `Tekton Pipeline` | Commit identity |

## Tasks

### 1. `git-clone`

Cluster task from OpenShift Pipelines, resolved from the `openshift-pipelines` namespace. TLS verification is on and the workspace is cleaned before checkout.

### 2. `buildah`

Builds with `FORMAT=oci`, `TLSVERIFY=true`, and pushes to the registry. The task exposes `IMAGE_DIGEST`, which is the only value CI trusts downstream.

### 3. `update-deployment`

A custom task with one step:

1. Clone the GitOps repository at the target revision.
2. Fail if `values.yaml` is missing or the digest is empty.
3. Replace the repository and digest entries.
4. Commit with `chore: deploy <repo>@<digest> [skip ci]`.
5. Push to the same branch.

The Git token is read from the `git-credentials` secret. Use a token that is safe in a URL, or switch the task to a Git credential helper if the token contains reserved characters.

Only two lines of `values.yaml` are rewritten:

```yaml
image:
  repository: us.icr.io/example-ns/hello-app
  digest: sha256:...
```

The chart renders `repository@digest` when a digest is present, and falls back to `repository:tag` only for local development.

## Why digest, not tag

A tag is mutable: `latest` or even `1.0.0` can be overwritten. A digest identifies exact bytes. Pinning the digest means:

- the image running in the cluster is the image that was scanned and tested;
- a rollback is a one-line Git revert;
- audit can map a pod to a build without trusting a tag.

## Argo CD policy

```yaml
syncPolicy:
  automated:
    prune: true
    selfHeal: true
  syncOptions:
    - ApplyOutOfSyncOnly=true
    - CreateNamespace=true
  retry:
    limit: 5
    backoff:
      duration: 5s
      factor: 2
      maxDuration: 3m
```

`prune` and `selfHeal` are deliberate. Without them, a deleted manifest leaves an orphaned resource and manual edits silently survive, which defeats GitOps.

## Optional: API-triggered sync

The lab version called the Argo CD API from a Tekton task. That path needs an Argo CD local account, an API token, RBAC to read the token secret, and a task that tolerates TLS. It is unnecessary when auto-sync is enabled and adds two pieces of long-lived state.

If an immediate sync is required, prefer a Git webhook into Argo CD over a token in the pipeline. The optional task is documented in [RUNBOOK.md](RUNBOOK.md) but is not part of the default pipeline.

## Hardening changes from the lab kit

| Lab version | This repository | Reason |
|---|---|---|
| `SSL_VERIFY=false`, `TLSVERIFY=false` | `true` | Prevent man-in-the-middle on clone and push |
| `curl -k` to Argo CD | No API call | Auto-sync; no insecure TLS |
| Deploy by tag | Deploy by digest | Immutable, auditable |
| API key in a notes file | Secret created from env | No credential in Git |
| `sed 's|image:.*|...'` over all lines | Anchored repository/digest update | Avoid rewriting unrelated image fields |
