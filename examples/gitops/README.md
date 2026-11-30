# Example GitOps repository content

Copy this directory into the root of the GitOps repository as `chart/`, so the path matches `manifests/argocd/01-application.yaml` and the pipeline default `chart/values.yaml`.

```text
hello-gitops/
  chart/
    Chart.yaml
    values.yaml
    templates/
      deployment.yaml
      service.yaml
```

The pipeline rewrites only `image.repository` and `image.digest` in `values.yaml`. Argo CD renders the chart and applies the result.
