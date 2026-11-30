# Services

Remote, fixed-scope engagements for Kubernetes/OpenShift delivery. Each offer lists deliverables and acceptance criteria so the engagement has a clear end.

## 1. GitOps pipeline build on ROKS or OpenShift (2–4 weeks)

**For**: teams deploying with `kubectl apply`, scripts or a single engineer.
**Deliverables**: Tekton pipeline, build task, manifest update task, Argo CD project and application, service accounts and secrets model, bootstrap and verification scripts, runbook.
**Acceptance**: a commit produces a new image digest and a Git commit; Argo CD syncs it; no kubeconfig exists in CI; rollback is demonstrated.

## 2. Pipeline audit and hardening (1–2 weeks)

**For**: existing pipelines with mutable tags, disabled TLS verification, stored kubeconfigs or shared credentials.
**Deliverables**: findings register, threat model, remediation patches, secret rotation plan.
**Acceptance**: every finding has evidence and a fix; no credential remains in Git; TLS verification is enabled end to end.

## 3. Jenkins to Tekton migration (3–6 weeks)

**For**: teams maintaining Jenkinsfiles and plugins on a managed platform.
**Deliverables**: job inventory, target pipeline design, shared task library, parallel run period, cutover plan.
**Acceptance**: the migrated pipeline produces the same artifact and deployment result; the Jenkins job is decommissioned after a stable parallel run.

## 4. Multi-environment promotion design (2–4 weeks)

**For**: teams that rebuild per environment or promote by copying images manually.
**Deliverables**: environment model, immutable artifact strategy, Argo CD application-of-applications or Kustomize overlays, approval gates.
**Acceptance**: one artifact is promoted through at least three environments; production requires approval; rollback is one Git revert.

## 5. ROKS platform delivery support (retainer)

**For**: platform teams that need an extra pair of hands for OpenShift, ingress, registry, storage or pipeline issues.
**Deliverables**: monthly review, change support, incident assistance, documentation updates.
**Acceptance**: agreed response window and a written summary for every engagement.

---

## How to start

Send the current pipeline (or a description), the cluster type, the registry and the target outcome. You get a scope draft with deliverables, assumptions and acceptance criteria before any work starts.

**Contact**: sun_liguo@aliyun.com · [GitHub](https://github.com/sundlslg)

## What I need from you

- Read-only access or exported pipeline definitions for assessment.
- A sandbox namespace and registry namespace for apply-level work.
- A named counterpart who can approve changes.
- Clarity on who owns the cluster and the Git organisation.
