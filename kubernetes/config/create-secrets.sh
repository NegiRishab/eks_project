#!/usr/bin/env bash
set -euo pipefail

: "${DB_URL:?Export DB_URL}"
: "${REDIS_PASSWORD:?Export REDIS_PASSWORD}"
: "${REDIS_URL:?Export REDIS_URL with URL-encoded password}"
: "${MONGO_ROOT_USERNAME:?Export MONGO_ROOT_USERNAME}"
: "${MONGO_ROOT_PASSWORD:?Export MONGO_ROOT_PASSWORD}"
: "${MONGO_URI:?Export MONGO_URI with authSource=admin}"
: "${JWT_SECRET:?Export JWT_SECRET}"
: "${FRONTEND_URL:?Export FRONTEND_URL}"
: "${PUBLIC_FRONTEND_URL:?Export PUBLIC_FRONTEND_URL}"

kubectl create secret generic devsync-secrets \
  --namespace devsync \
  --from-literal=DB_URL="$DB_URL" \
  --from-literal=REDIS_PASSWORD="$REDIS_PASSWORD" \
  --from-literal=REDIS_URL="$REDIS_URL" \
  --from-literal=MONGO_ROOT_USERNAME="$MONGO_ROOT_USERNAME" \
  --from-literal=MONGO_ROOT_PASSWORD="$MONGO_ROOT_PASSWORD" \
  --from-literal=MONGO_URI="$MONGO_URI" \
  --from-literal=JWT_SECRET="$JWT_SECRET" \
  --from-literal=FRONTEND_URL="$FRONTEND_URL" \
  --from-literal=PUBLIC_FRONTEND_URL="$PUBLIC_FRONTEND_URL" \
  --dry-run=client -o yaml | kubectl apply -f -

echo "Updated Secret devsync-secrets in namespace devsync."
