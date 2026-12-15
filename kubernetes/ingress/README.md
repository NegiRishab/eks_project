# Public ALB access for DevSync

This directory contains the internet-facing ALB Ingress. The ALB sends all
requests to the existing `frontend` ClusterIP Service on port 8080. The
frontend's existing Nginx configuration continues to proxy `/api/` to the
backend and `/chat/` to the chat service.

## Prerequisites

1. Apply the Terraform changes in `terraform/eks`. They create a dedicated
   IAM policy, IAM role, and EKS Pod Identity association for the controller.
2. Confirm the `eks-pod-identity-agent` add-on is healthy.
3. Confirm at least two worker nodes are Ready and public subnets have the
   `kubernetes.io/role/elb=1` tag.
4. Install Helm locally and configure kubectl for `devsync-eks`.

## Install the AWS Load Balancer Controller

The controller version below is pinned to the version in the AWS EKS Helm
installation guide. Upgrade it deliberately rather than tracking an
unreviewed latest chart.

```bash
aws eks update-kubeconfig \
  --region ap-southeast-2 \
  --name devsync-eks \
  --profile stack-of-dreams

kubectl get nodes
kubectl get pods -n kube-system -l app.kubernetes.io/name=eks-pod-identity-agent

helm repo add eks https://aws.github.io/eks-charts
helm repo update eks

VPC_ID="$(terraform -chdir=terraform/networking output -raw vpc_id)"

helm install aws-load-balancer-controller eks/aws-load-balancer-controller \
  --namespace kube-system \
  --version 3.6.3 \
  --set clusterName=devsync-eks \
  --set region=ap-southeast-2 \
  --set vpcId="$VPC_ID" \
  --set serviceAccount.create=true \
  --set serviceAccount.name=aws-load-balancer-controller

kubectl rollout status deployment/aws-load-balancer-controller -n kube-system
```

The IAM role is delivered to this service account by the Terraform-managed
EKS Pod Identity association. Do not attach the controller policy to the
worker-node role.

## Create the Ingress

Apply this only after the controller deployment is Ready and the
`devsync` namespace and `frontend` Service exist:

```bash
kubectl apply -f kubernetes/ingress/devsync-ingress.yaml
kubectl get ingress devsync-public -n devsync -w
```

Wait for the Ingress ADDRESS field to show the AWS ALB DNS name. Then test:

```bash
curl -i http://<ALB-DNS-NAME>/healthz
```

Use that exact HTTP origin for both `FRONTEND_URL` and
`PUBLIC_FRONTEND_URL` in the local `.env` file. After updating the
Kubernetes Secrets, restart/redeploy the backend and chat workloads as
appropriate.

## Cleanup

To stop ALB charges when you are finished, first delete the Ingress:

```bash
kubectl delete -f kubernetes/ingress/devsync-ingress.yaml
```

Wait until the ALB is deleted in EC2 > Load Balancers. The controller and its
IAM role can remain installed for future practice. If removing the controller
entirely, uninstall its Helm release before removing the Terraform-managed
Pod Identity association and IAM resources.
