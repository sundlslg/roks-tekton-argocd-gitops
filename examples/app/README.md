# Example application

A dependency-free Python HTTP service used by the pipeline demo. It returns the running version and pod hostname, which makes a rolling update visible.

```bash
docker build -t hello-app:dev .
docker run --rm -p 8080:8080 hello-app:dev
curl localhost:8080
```
