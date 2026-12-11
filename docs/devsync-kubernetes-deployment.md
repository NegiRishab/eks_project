# DevSync Kubernetes deployment

## Workload architecture

- Frontend: existing Nginx image, Deployment (2 replicas), ClusterIP Service on port 8080.
- Main backend: existing NestJS image, Deployment (2 replicas), ClusterIP Service on port 5000.
- Chat: existing WebSocket image, Deployment (2 replicas), ClusterIP Service on port 4000.
- Redis: one disposable Redis Deployment, no PVC, RDB snapshots disabled, AOF disabled, authenticated with a Kubernetes Secret.
- MongoDB: one StatefulSet replica with a 20 GiB gp3 EBS PVC.
- PostgreSQL: existing Amazon RDS instance; no PostgreSQL Pod is deployed.
- Migration: one-shot Kubernetes Job using the existing migration image.

## Important Redis behavior

Both backend and chat connect to the same Redis Service at redis:6379. The Redis Pod has no persistent volume and does not write RDB/AOF files. Cache contents are disposable and are lost when the Pod is replaced. Do not scale this Deployment to multiple replicas: independent Redis servers do not share keys or Pub/Sub messages. Redis replication/Sentinel/Cluster is a separate design requiring explicit configuration and application/client compatibility.

## MongoDB storage

MongoDB is a StatefulSet with volumeClaimTemplates. Kubernetes creates a PVC named mongodb-data-mongodb-0 and the EBS CSI driver dynamically provisions an EBS volume using StorageClass gp3. The volume survives Pod replacement and normal StatefulSet rescheduling, but it is Availability-Zone-bound and is not a backup. Configure backups separately before treating this as production data.

The MongoDB deployment has one replica. A StatefulSet provides stable identity and volume association; it does not automatically create a MongoDB replica set or primary/secondary replication.

## EBS CSI driver prerequisite

The EKS managed add-on aws-ebs-csi-driver uses EKS Pod Identity and an IAM role with AmazonEBSCSIDriverPolicy. The EKS Pod Identity Agent is already part of the cluster add-ons. Terraform configures the add-on and role in terraform/eks.

## Secrets: do not commit values

Export real values in your local shell, then run:

```bash
kubectl apply -f kubernetes/namespaces/devsync.yaml
kubectl apply -f kubernetes/config/configmap.yaml

export DB_URL='postgresql://...'
export REDIS_PASSWORD='...'
export REDIS_URL='redis://:<URL-ENCODED-PASSWORD>@redis:6379'
export MONGO_ROOT_USERNAME='...'
export MONGO_ROOT_PASSWORD='...'
export MONGO_URI='mongodb://<username>:<password>@mongodb:27017/devsync_chat?authSource=admin'
export JWT_SECRET='...'
export FRONTEND_URL='https://<your-frontend-host>'
export PUBLIC_FRONTEND_URL='https://<your-public-frontend-host>'

bash kubernetes/config/create-secrets.sh
```

If MongoDB credentials contain URI-reserved characters, URL-encode the username and password in MONGO_URI. Likewise URL-encode the Redis password in REDIS_URL. Do not paste credentials into GitHub, chat, shell history, or screenshots. For production, use AWS Secrets Manager with an appropriate secrets integration rather than manually managed Kubernetes Secrets.

The ConfigMap contains only non-sensitive service names and ports. Kubernetes Secrets are base64-encoded by the API and are not automatically encrypted in Git; never commit a rendered Secret manifest.

## RDS CA bundle

Download the current official AWS RDS global CA bundle to a local file named global-bundle.pem. Create/update the ConfigMap from that local file:

```bash
kubectl create configmap rds-ca-bundle \
  --namespace devsync \
  --from-file=global-bundle.pem=./global-bundle.pem \
  --dry-run=client -o yaml | kubectl apply -f -
```

Do not commit the downloaded certificate bundle or a rendered ConfigMap containing it to the repository.

## Apply order

Do not apply application manifests until both EKS nodes are Ready, the EBS CSI add-on is Active, and the required Secret and RDS CA ConfigMap exist.

```bash
kubectl apply -f kubernetes/namespaces/devsync.yaml
kubectl apply -f kubernetes/config/configmap.yaml
kubectl apply -f kubernetes/data/storageclass-gp3.yaml
kubectl apply -f kubernetes/data/redis.yaml
kubectl apply -f kubernetes/data/mongodb.yaml
kubectl get pods,pvc,services -n devsync -o wide
```

Wait for MongoDB PVC to bind and MongoDB to become Ready before running the migration Job. Then apply backend/chat, frontend, and Services:

```bash
kubectl apply -f kubernetes/services/services.yaml
kubectl apply -f kubernetes/application/migration-job.yaml
kubectl get jobs,pods -n devsync
kubectl logs job/devsync-db-migration -n devsync
kubectl apply -f kubernetes/application/backend.yaml
kubectl apply -f kubernetes/application/chat.yaml
kubectl apply -f kubernetes/application/frontend.yaml
```

The frontend image's existing Nginx configuration proxies API and chat paths to the Compose service names. The Kubernetes Services deliberately retain the names backend and chat, so those upstream names resolve through cluster DNS. Verify this behavior against the existing image when testing.

## Operational checks

```bash
kubectl get all,pvc -n devsync -o wide
kubectl describe pod -n devsync <pod-name>
kubectl logs -n devsync deployment/backend
kubectl logs -n devsync deployment/chat
kubectl get endpoints -n devsync
```

No Ingress or public LoadBalancer is created here. External access will be added separately using AWS Load Balancer Controller and an Ingress resource after internal service connectivity is validated.
