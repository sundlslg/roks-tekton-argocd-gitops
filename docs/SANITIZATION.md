# Sanitization notes

This repository is a rewritten reference implementation. It is not a copy of client code, client documents or the original lab repository.

## Removed

| Category | Examples | Replacement |
|---|---|---|
| Client identity | Organisation, programme name, country | "an enterprise application delivery programme" |
| Internal Git | Internal Git host, user and repository paths | `github.com/example-org/...` |
| Registry | Registry namespace and image names | `us.icr.io/example-ns/...` |
| Cluster | Namespace, apps domain, Argo CD server URL, admin user | `demo-cicd`, `openshift-gitops`, example URLs |
| Account | IBM Cloud account ID, CRN, IAM key ID | Removed |
| People | Names, email addresses, commit identities | `tekton@example.com`, `git-bot` |
| Secrets | IAM API key, Git tokens, Argo CD token, kubeconfig | Not present |
| Diagram | Screenshot with real registry and repository labels | Redrawn with example values |

## Credential incident in the source kit

The original notes file contained a **live IAM API key in plaintext** and an email address. Publishing that file, even in a private repository, is a credential leak.

Actions required regardless of this repository:

1. Revoke the exposed API key in IBM Cloud IAM.
2. Issue a new key scoped to the registry namespace only.
3. Review registry pull/push activity for the period the key was exposed.
4. Remove the notes file from any repository history, not just the working tree.

No key, token or account identifier from the source kit appears in this repository.

## Verification

The client name, internal Git host, registry namespace, cluster domain and account identifiers are deliberately **not written down in this repository**, including in this checklist. Keep that list in a private note and run the check against it.

```bash
# Private identifier list, never committed
grep -rIn -f /path/to/private-identifiers.txt . || echo clean

# Generic credential patterns that are safe to publish
grep -rInE "ApiKey-|client_secret|BEGIN .*PRIVATE KEY" . || true
```

The first and third commands must return no matches. The second may match documentation that discusses secret handling.

## What remains

- Product names (IBM Cloud, ROKS, OpenShift, Tekton, Argo CD) — required to describe the solution.
- The pipeline pattern, task boundaries, digest pinning and Argo CD policy — industry practice.
- Scale indicators such as one cluster, one application and two credentials — no client-identifying data.

## Legal note

No client document, screenshot, source file or manifest is reproduced. The manifests were rewritten with example values. The client is described only by sector and delivery shape, which is common in public references.
