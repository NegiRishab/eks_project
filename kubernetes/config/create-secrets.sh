#!/usr/bin/env bash
# Create/update DevSync application and MongoDB internal-auth Secrets.
#
# Required values must be exported in the current shell. Never commit rendered
# Secret manifests or print Secret values to logs.

set -euo pipefail

required_vars=(
  DB_URL
  REDIS_PASSWORD
  MONGO_ROOT_USERNAME
  MONGO_ROOT_PASSWORD
  MONGO_REPLICA_SET_KEY
  JWT_SECRET
  FRONTEND_URL
  PUBLIC_FRONTEND_URL
)

for name in "${required_vars[@]}"; do
  if [[ -z "${!name:-}" ]]; then
    printf 'ERROR: %s is required. Export it before running this script.\n' "$name" >&2
    exit 1
  fi
done

JWT_EXPIRES_IN_HOURS="${JWT_EXPIRES_IN_HOURS:-24}"
JWT_REFRESH_EXPIRES_IN_DAYS="${JWT_REFRESH_EXPIRES_IN_DAYS:-7}"
CLOUDINARY_CLOUD_NAME="${CLOUDINARY_CLOUD_NAME:-}"
CLOUDINARY_API_KEY="${CLOUDINARY_API_KEY:-}"
CLOUDINARY_API_SECRET="${CLOUDINARY_API_SECRET:-}"
ELASTIC_EMAIL_API_KEY="${ELASTIC_EMAIL_API_KEY:-}"
ELASTIC_EMAIL_FROM="${ELASTIC_EMAIL_FROM:-}"

REDIS_URL="$(REDIS_PASSWORD="$REDIS_PASSWORD" python3 -c 'import os, urllib.parse; print("redis://:" + urllib.parse.quote(os.environ["REDIS_PASSWORD"], safe="") + "@redis:6379")')"
MONGO_URI="$(MONGO_ROOT_USERNAME="$MONGO_ROOT_USERNAME" MONGO_ROOT_PASSWORD="$MONGO_ROOT_PASSWORD" python3 -c 'import os, urllib.parse; u=urllib.parse.quote(os.environ["MONGO_ROOT_USERNAME"], safe=""); p=urllib.parse.quote(os.environ["MONGO_ROOT_PASSWORD"], safe=""); hosts=",".join(f"mongodb-{i}.mongodb-headless.devsync.svc.cluster.local:27017" for i in range(3)); print(f"mongodb://{u}:{p}@{hosts}/devsync_chat?authSource=admin&replicaSet=rs0&readPreference=secondaryPreferred")')"

kubectl create secret generic devsync-secrets \
  --namespace devsync \
  --from-literal=DB_URL="$DB_URL" \
  --from-literal=REDIS_PASSWORD="$REDIS_PASSWORD" \
  --from-literal=REDIS_URL="$REDIS_URL" \
  --from-literal=MONGO_ROOT_USERNAME="$MONGO_ROOT_USERNAME" \
  --from-literal=MONGO_ROOT_PASSWORD="$MONGO_ROOT_PASSWORD" \
  --from-literal=MONGO_URI="$MONGO_URI" \
  --from-literal=JWT_SECRET="$JWT_SECRET" \
  --from-literal=JWT_EXPIRES_IN_HOURS="$JWT_EXPIRES_IN_HOURS" \
  --from-literal=JWT_REFRESH_EXPIRES_IN_DAYS="$JWT_REFRESH_EXPIRES_IN_DAYS" \
  --from-literal=FRONTEND_URL="$FRONTEND_URL" \
  --from-literal=PUBLIC_FRONTEND_URL="$PUBLIC_FRONTEND_URL" \
  --from-literal=CLOUDINARY_CLOUD_NAME="$CLOUDINARY_CLOUD_NAME" \
  --from-literal=CLOUDINARY_API_KEY="$CLOUDINARY_API_KEY" \
  --from-literal=CLOUDINARY_API_SECRET="$CLOUDINARY_API_SECRET" \
  --from-literal=ELASTIC_EMAIL_API_KEY="$ELASTIC_EMAIL_API_KEY" \
  --from-literal=ELASTIC_EMAIL_FROM="$ELASTIC_EMAIL_FROM" \
  --dry-run=client -o yaml | kubectl apply -f -

# Use a separate Secret for MongoDB member-to-member authentication.
# This key must be identical on all three MongoDB StatefulSet members.
keyfile_tmp="$(mktemp)"
trap 'rm -f "$keyfile_tmp"' EXIT
chmod 0600 "$keyfile_tmp"
printf '%s' "$MONGO_REPLICA_SET_KEY" > "$keyfile_tmp"
kubectl create secret generic mongodb-internal-auth \
  --namespace devsync \
  --from-file=keyfile="$keyfile_tmp" \
  --dry-run=client -o yaml | kubectl apply -f -

# Secret-backed environment variables are loaded when containers start.
for deployment in backend chat; do
  if kubectl get deployment "$deployment" --namespace devsync >/dev/null 2>&1; then
    kubectl rollout restart "deployment/$deployment" --namespace devsync
  fi
done

echo "Updated devsync-secrets and mongodb-internal-auth in namespace devsync."
echo "The Chat service receives MONGO_URI; the main backend does not."
echo "Do not commit or print either Secret."
