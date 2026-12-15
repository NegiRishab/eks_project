# DevSync EKS Monitoring

This directory installs the Kubernetes monitoring stack with the
`prometheus-community/kube-prometheus-stack` Helm chart.

## Components

- Prometheus: collects Kubernetes and node metrics; 7-day retention.
- Grafana: dashboards; internal ClusterIP service; persistent gp3 volume.
- Alertmanager: installed now; AWS SES email routing is configured in a later phase.
- Node Exporter: worker-node metrics.
- kube-state-metrics: Kubernetes object and workload state metrics.
- Prometheus Operator: manages Prometheus and Alertmanager resources.

The EKS-managed control-plane components kube-controller-manager, scheduler,
and etcd are disabled because their metrics endpoints are not exposed to
in-cluster scraping in the same way as a self-managed Kubernetes control plane.

## Prerequisites

- kubectl context points to `devsync-eks`.
- Helm 3 is installed.
- The `gp3` StorageClass exists (see `kubernetes/data/storageclass-gp3.yaml`).
- The cluster has sufficient spare CPU and memory for monitoring workloads.

## Install

From the repository root:

```bash
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update

kubectl create namespace monitoring --dry-run=client -o yaml | kubectl apply -f -

# Create the Grafana admin credential outside Git.
read -s -p "Grafana admin password: " GRAFANA_PASSWORD
echo
kubectl create secret generic grafana-admin \
  --namespace monitoring \
  --from-literal=admin-user=admin \
  --from-literal=admin-password="$GRAFANA_PASSWORD" \
  --dry-run=client -o yaml | kubectl apply -f -
unset GRAFANA_PASSWORD

helm upgrade --install devsync-monitoring prometheus-community/kube-prometheus-stack \
  --namespace monitoring \
  --values kubernetes/monitoring/values.yaml \
  --wait --timeout 15m
```

## Verify

```bash
kubectl get pods -n monitoring
kubectl get svc -n monitoring
kubectl get pvc -n monitoring
kubectl get prometheus,alertmanager -n monitoring
```

## Access Grafana locally

```bash
kubectl port-forward -n monitoring svc/devsync-monitoring-grafana 3000:80
```

Open `http://localhost:3000` and sign in with username `admin` and the
password entered when creating the `grafana-admin` Secret.

Prometheus can be accessed locally in another terminal:

```bash
kubectl port-forward -n monitoring svc/devsync-monitoring-kube-prometheus-prometheus 9090:9090
```

Open `http://localhost:9090`.

## Storage and cost notes

- Prometheus uses a 20Gi encrypted gp3 EBS PVC and retains up to 7 days of data
  (also capped at 15GB).
- Grafana uses a 5Gi gp3 EBS PVC.
- Alertmanager state is ephemeral for this learning setup.
- Services remain ClusterIP; do not expose Grafana or Prometheus through the
  public ALB.
- EBS volumes and the additional monitoring Pods incur AWS charges.
- Review node capacity with `kubectl top nodes` before installation.

## Later phase

Configure Alertmanager email routing through AWS SES. Do not commit SMTP
credentials, SES SMTP passwords, or Grafana passwords to this repository.
