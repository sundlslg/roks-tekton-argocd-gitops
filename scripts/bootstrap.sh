#!/usr/bin/env bash
# Create the namespace, credentials and Tekton resources.
# Secrets are read from environment variables and never written to disk.
set -euo pipefail

NAMESPACE="${NAMESPACE:-demo-cicd}"
ICR_SERVER="${ICR_SERVER:-us.icr.io}"
ICR_NAMESPACE="${ICR_NAMESPACE:-example-ns}"
GIT_HOST="${GIT_HOST:-https://github.com}"

for var in ICR_APIKEY GIT_USERNAME GIT_TOKEN; do
  if [ -z "${!var:-}" ]; then
    echo "ERROR: $var is not set."
    exit 1
  fi
done

command -v oc >/dev/null || { echo "ERROR: oc CLI not found."; exit 1; }

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"

echo "Using namespace: $NAMESPACE"
oc get namespace "$NAMESPACE" >/dev/null 2>&1 || oc new-project "$NAMESPACE" >/dev/null

echo "Creating registry secret..."
oc create secret docker-registry icr-secret -n "$NAMESPACE" \
  --docker-server="$ICR_SERVER" \
  --docker-username=iamapikey \
  --docker-password="$ICR_APIKEY" \
  --dry-run=client -o yaml | oc apply -f - >/dev/null

echo "Creating Git credentials..."
oc create secret generic git-credentials -n "$NAMESPACE" \
  --type=kubernetes.io/basic-auth \
  --from-literal=username="$GIT_USERNAME" \
  --from-literal=password="$GIT_TOKEN" \
  --dry-run=client -o yaml | oc apply -f - >/dev/null
oc annotate secret git-credentials -n "$NAMESPACE" \
  "tekton.dev/git-0=$GIT_HOST" --overwrite >/dev/null

echo "Applying Tekton resources..."
oc apply -f "$REPO_ROOT/manifests/tekton/00-namespace.yaml"
oc apply -f "$REPO_ROOT/manifests/tekton/01-serviceaccount.yaml"
oc apply -f "$REPO_ROOT/manifests/tekton/02-pvc.yaml"
oc apply -f "$REPO_ROOT/manifests/tekton/03-task-update-deployment.yaml"
oc apply -f "$REPO_ROOT/manifests/tekton/04-pipeline.yaml"

cat <<EOF

Bootstrap complete.

Next steps:
  1. Set image-repo in manifests/tekton/05-pipelinerun.yaml to:
     ${ICR_SERVER}/${ICR_NAMESPACE}/hello-app
  2. Create the Argo CD repository secret and apply manifests/argocd/.
  3. Run: oc apply -f manifests/tekton/05-pipelinerun.yaml
  4. Watch: tkn pipelinerun logs -f -n $NAMESPACE --last

No secret value was printed or written to the repository.
EOF
