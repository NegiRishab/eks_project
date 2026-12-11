#!/usr/bin/env bash
# Create or update the DevSync Kubernetes Secret.
#
# Export the required values in your shell before running this script.
# REDIS_URL and MONGO_URI are constructed here using the in-cluster Service
# names, so credentials containing URI-special characters are URL-encoded.

set -euo pipefail

required_vars=(
  DB_URL
  REDIS_PASSWORD
  MONGO_ROOT_USERNAME
  MONGO_ROOT_PASSWORD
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

# These values are optional for local/practice deployments. Empty values are
# stored so the Secret has the complete, predictable set of application keys.
JWT_EXPIRES_IN_HOURS="${JWT_EXPIRES_IN_HOURS:-24}"
JWT_REFRESH_EXPIRES_IN_DAYS="${JWT_REFRESH_EXPIRES_IN_DAYS:-7}"
CLOUDINARY_CLOUD_NAME="${CLOUDINARY_CLOUD_NAME:-}"
CLOUDINARY_API_KEY="${CLOUDINARY_API_KEY:-}"
CLOUDINARY_API_SECRET="${CLOUDINARY_API_SECRET:-}"
ELASTIC_EMAIL_API_KEY="${ELASTIC_EMAIL_API_KEY:-}"
ELASTIC_EMAIL_FROM="${ELASTIC_EMAIL_FROM:-}"

# Encode credentials so characters such as @, :, /, ?, and # do not break URIs.
REDIS_URL="$(REDIS_PASSWORD="$REDIS_PASSWORD" python3 -c 'import os, urllib.parse; print("redis://:" + urllib.parse.quote(os.environ["REDIS_PASSWORD"], safe="") + "@redis:6379")')"
MONGO_URI="$(MONGO_ROOT_USERNAME="$MONGO_ROOT_USERNAME" MONGO_ROOT_PASSWORD="$MONGO_ROOT_PASSWORD" python3 -c 'import os, urllib.parse; u=urllib.parse.quote(os.environ["MONGO_ROOT_USERNAME"], safe=""); p=urllib.parse.quote(os.environ["MONGO_ROOT_PASSWORD"], safe=""); print(f"mongodb://{u}:{p}@mongodb:27017/devsync_chat?authSource=admin")')"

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

# Environment variables sourced from a Secret are read when a container starts.
# Restart existing app deployments so changed URLs/credentials take effect.
for deployment in backend chat; do
  if kubectl get deployment "$deployment" --namespace devsync >/dev/null 2>&1; then
    kubectl rollout restart "deployment/$deployment" --namespace devsync
  fi
done

echo "Updated Secret devsync-secrets in namespace devsync."
echo "Existing backend/chat deployments were asked to restart so they load the new values."
echo "The Secret contains credentials and application environment values; do not print or commit it."
