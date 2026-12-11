# DevSync Redis on EKS

## Design

DevSync Redis is initially deployed as a Kubernetes Deployment with one
replica and an internal ClusterIP Service in the `devsync` namespace.

- Image: `redis:7.4-alpine`
- Service DNS: `redis.devsync.svc.cluster.local`
- Service port: TCP `6379`
- Storage: no PersistentVolumeClaim and no persistent Redis snapshots/AOF
- Eviction: `allkeys-lru`, with a 192 MiB Redis max-memory setting
- Kubernetes resources: 100m CPU / 128 MiB memory requested; 250m CPU /
  256 MiB memory limited

The Redis server is explicitly configured with RDB snapshots and AOF disabled.
Its data is intentionally disposable and can be lost when the Pod is replaced.
The Service is ClusterIP-only and is not exposed directly to the internet.

## Important application check

Before connecting DevSync workloads, confirm how the existing backend and chat
services use Redis. This no-volume configuration is appropriate for disposable
cache data. It is not appropriate for data that must survive restarts, such as
durable queues, irreplaceable sessions, or application state. If Redis carries
such data, revisit the storage/managed-service design before deployment.

The application containers must use the Redis hostname and port expected by
their existing configuration. Do not assume environment variable names until
the current application configuration has been checked.

## Apply

Create the namespace first, then apply the Redis workload:

```bash
kubectl apply -f kubernetes/namespaces/devsync.yaml
kubectl apply -f kubernetes/data/redis.yaml
kubectl get deployment,service,pods -n devsync -o wide
```

Expected in-cluster address:

```text
redis.devsync.svc.cluster.local:6379
```

This manifest is a learning baseline, not a highly available Redis design.
A single Deployment replica does not provide Redis replication or failover.
