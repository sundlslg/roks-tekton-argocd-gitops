#!/usr/bin/env bash
# Read-only checks after a pipeline run and an Argo CD sync.
set -uo pipefail

NAMESPACE="${NAMESPACE:-demo-cicd}"
ARGO_NAMESPACE="${ARGO_NAMESPACE:-openshift-gitops}"
APP_NAME="${APP_NAME:-hello-app}"
failures=0

check() {
  local description="$1"
  shift
  if "$@" >/dev/null 2>&1; then
    echo "PASS: $description"
  else
    echo "FAIL: $description"
    failures=$((failures + 1))
  fi
}

check "service account tekton-builder exists" oc get sa tekton-builder -n "$NAMESPACE"
check "pipeline build-and-deploy exists" tkn pipeline describe build-and-deploy -n "$NAMESPACE"
check "PVC tekton-workspace is bound" bash -c "oc get pvc tekton-workspace -n '$NAMESPACE' -o jsonpath='{.status.phase}' | grep -q Bound"
check "Argo CD application exists" oc get application "$APP_NAME" -n "$ARGO_NAMESPACE"
check "Argo CD application is Synced" bash -c "oc get application '$APP_NAME' -n '$ARGO_NAMESPACE' -o jsonpath='{.status.sync.status}' | grep -q Synced"
check "deployment is available" oc get deployment "$APP_NAME" -n "$NAMESPACE"

echo
echo "Current image:"
oc get deployment "$APP_NAME" -n "$NAMESPACE" \
  -o jsonpath='{.spec.template.spec.containers[0].image}{"\n"}' 2>/dev/null || true

if [ "$failures" -ne 0 ]; then
  echo "$failures check(s) failed."
  exit 1
fi
echo "All checks passed."
