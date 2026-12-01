#!/usr/bin/env bash
# Run from a trusted machine with kubectl context pointing to the existing cluster.
# Prompts for values and uses a short-lived protected temp file rather than CLI literals.
set -euo pipefail
umask 077
NAMESPACE="${NAMESPACE:-vscart}"
kubectl get namespace "$NAMESPACE" >/dev/null 2>&1 || kubectl create namespace "$NAMESPACE"

read -rp "Existing RDS DB username: " DB_USER
read -rsp "Existing RDS DB password: " DB_PASSWORD; echo
read -rsp "New JWT secret (minimum 32 characters): " JWT_SECRET; echo
if [ "${#JWT_SECRET}" -lt 32 ]; then echo "JWT secret must be at least 32 characters" >&2; exit 1; fi
TMP_ENV="$(mktemp)"
trap 'rm -f "$TMP_ENV"' EXIT
chmod 600 "$TMP_ENV"
printf 'DB_USER=%s\nDB_PASSWORD=%s\nJWT_SECRET=%s\n' "$DB_USER" "$DB_PASSWORD" "$JWT_SECRET" > "$TMP_ENV"
kubectl -n "$NAMESPACE" create secret generic vscart-db-secret \
  --from-env-file="$TMP_ENV" \
  --dry-run=client -o yaml | kubectl apply -f -
echo "Kubernetes application secret created/updated."
