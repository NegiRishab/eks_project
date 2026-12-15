#!/usr/bin/env bash
# Create/update DevSync application and MongoDB internal-auth Secrets.
#
# Required values must be exported in the current shell. Temporary files are
# permission-restricted and removed when this script exits.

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

secret_env_tmp="$(mktemp)"
keyfile_tmp="$(mktemp)"
trap 'rm -f "$secret_env_tmp" "$keyfile_tmp"' EXIT
chmod 0600 "$secret_env_tmp" "$keyfile_tmp"

# Keep secret values out of kubectl's process arguments.
{
  printf 'DB_URL=%s\n' "$DB_URL"
  printf 'REDIS_PASSWORD=%s\n' "$REDIS_PASSWORD"
  printf 'REDIS_URL=%s\n' "$REDIS_URL"
  printf 'MONGO_ROOT_USERNAME=%s\n' "$MONGO_ROOT_USERNAME"
  printf 'MONGO_ROOT_PASSWORD=%s\n' "$MONGO_ROOT_PASSWORD"
  printf 'MONGO_URI=%s\n' "$MONGO_URI"
  printf 'JWT_SECRET=%s\n' "$JWT_SECRET"
  printf 'JWT_EXPIRES_IN_HOURS=%s\n' "$JWT_EXPIRES_IN_HOURS"
  printf 'JWT_REFRESH_EXPIRES_IN_DAYS=%s\n' "$JWT_REFRESH_EXPIRES_IN_DAYS"
  printf 'FRONTEND_URL=%s\n' "$FRONTEND_URL"
  printf 'PUBLIC_FRONTEND_URL=%s\n' "$PUBLIC_FRONTEND_URL"
  printf 'CLOUDINARY_CLOUD_NAME=%s\n' "$CLOUDINARY_CLOUD_NAME"
  printf 'CLOUDINARY_API_KEY=%s\n' "$CLOUDINARY_API_KEY"
  printf 'CLOUDINARY_API_SECRET=%s\n' "$CLOUDINARY_API_SECRET"
  printf 'ELASTIC_EMAIL_API_KEY=%s\n' "$ELASTIC_EMAIL_API_KEY"
  printf 'ELASTIC_EMAIL_FROM=%s\n' "$ELASTIC_EMAIL_FROM"
} > "$secret_env_tmp"

kubectl create secret generic devsync-secrets \
  --namespace devsync \
  --from-env-file="$secret_env_tmp" \
  --dry-run=client -o yaml | kubectl apply -f -

# The key must be identical on all three MongoDB StatefulSet members.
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
