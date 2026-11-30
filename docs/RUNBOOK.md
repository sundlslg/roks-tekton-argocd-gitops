# Runbook

Everything below assumes you are logged in to the target ROKS cluster with `oc` and that OpenShift Pipelines and OpenShift GitOps are installed.

## 1. Prepare the namespace and credentials

```bash
export NAMESPACE=demo-cicd
export ICR_SERVER=us.icr.io
export ICR_NAMESPACE=example-ns
export ICR_APIKEY='...'
export GIT_USERNAME='git-bot'
export GIT_TOKEN='...'

oc new-project "$NAMESPACE" 2>/dev/null || oc project "$NAMESPACE"

# Registry pull/push secret
oc create secret docker-registry icr-secret -n "$NAMESPACE" \
  --docker-server="$ICR_SERVER" \
  --docker-username=iamapikey \
  --docker-password="$ICR_APIKEY" \
  --dry-run=client -o yaml | oc apply -f -

# Git basic-auth secret used by the clone and update tasks
oc create secret generic git-credentials -n "$NAMESPACE" \
  --type=kubernetes.io/basic-auth \
  --from-literal=username="$GIT_USERNAME" \
  --from-literal=password="$GIT_TOKEN" \
  --dry-run=client -o yaml | oc apply -f -
oc annotate secret git-credentials -n "$NAMESPACE" \
  tekton.dev/git-0=https://github.com --overwrite
```

`bootstrap.sh` performs these steps and applies the Tekton manifests.

## 2. Apply the Tekton resources

```bash
oc apply -f manifests/tekton/00-namespace.yaml
oc apply -f manifests/tekton/01-serviceaccount.yaml
oc apply -f manifests/tekton/02-pvc.yaml
oc apply -f manifests/tekton/03-task-update-deployment.yaml
oc apply -f manifests/tekton/04-pipeline.yaml
```

If the pipeline pods fail with a permission error from Buildah, the platform team can bind the pipeline SCC to the service account:

```bash
oc adm policy add-scc-to-user pipelines-scc -z tekton-builder -n demo-cicd
```

This requires cluster-admin and is intentionally not automated.

## 3. Connect Argo CD to the GitOps repository

Create the repository secret in the Argo CD namespace:

```bash
oc create secret generic hello-gitops-repo -n openshift-gitops \
  --from-literal=type=git \
  --from-literal=url=https://github.com/example-org/hello-gitops.git \
  --from-literal=username="$GIT_USERNAME" \
  --from-literal=password="$GIT_TOKEN" \
  --dry-run=client -o yaml | oc apply -f -
oc label secret hello-gitops-repo -n openshift-gitops \
  argocd.argoproj.io/secret-type=repository --overwrite

oc apply -f manifests/argocd/00-project.yaml
oc apply -f manifests/argocd/01-application.yaml
```

A read-only token is sufficient for Argo CD. Do not reuse the CI write token.

## 4. Run the pipeline

Edit the parameters in `manifests/tekton/05-pipelinerun.yaml`, then:

```bash
oc apply -f manifests/tekton/05-pipelinerun.yaml
tkn pipelinerun logs -f -n demo-cicd --last
```

Or start it directly:

```bash
tkn pipeline start build-and-deploy -n demo-cicd \
  --serviceaccount tekton-builder \
  --workspace name=source-workspace,claimName=tekton-workspace \
  --param app-repo-url=https://github.com/example-org/hello-app.git \
  --param image-repo=us.icr.io/example-ns/hello-app \
  --param image-tag=1.0.0 \
  --param deployment-repo-url=https://github.com/example-org/hello-gitops.git \
  --showlog
```

## 5. Verify

```bash
./scripts/verify.sh

# Expected: Synced / Healthy
oc get application hello-app -n openshift-gitops \
  -o jsonpath='{.status.sync.status} {.status.health.status}{"\n"}'

# Expected: repository@sha256:...
oc get deployment hello-app -n demo-cicd \
  -o jsonpath='{.spec.template.spec.containers[0].image}{"\n"}'
```

## 6. Roll back

Preferred: revert the values commit.

```bash
git revert <commit-sha>
git push
```

Argo CD detects the revert and restores the previous digest. A direct Argo rollback is also possible:

```bash
argocd app history hello-app
argocd app rollback hello-app <history-id>
```

## 7. Rotate credentials

| Credential | Rotation |
|---|---|
| IAM API key | Create a new key, update `icr-secret`, delete the old key |
| Git token (CI) | Issue a new fine-grained token with write on the GitOps repo only |
| Git token (Argo) | Issue a read-only token, update the Argo CD repository secret |
| Argo API token (optional) | Delete the local account or token if the API path is not used |

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `ImagePullBackOff` | Missing or wrong `icr-secret` | Recreate the secret; confirm it is in `imagePullSecrets` of the service account |
| `Authentication failed` on clone | Token expired or wrong scope | Recreate `git-credentials`; confirm the `tekton.dev/git-0` annotation |
| `values.yaml not found` | Wrong `helm-values-path` | Point to `chart/values.yaml` in the GitOps repo |
| Update task pushes nothing | Digest empty | Confirm the Buildah task result is `IMAGE_DIGEST` |
| Argo CD `Unknown` | Repository secret or network | Check the Argo CD repo secret and `argocd repo list` |
| PVC `Pending` | Storage class not available | Use the storage class supported by the cluster |
| Buildah permission denied | SCC not bound | Bind `pipelines-scc` to the service account |
| Sync loop / constant OutOfSync | A controller mutates a field Argo manages | Add the field to `ignoreDifferences` or stop mutating it |
