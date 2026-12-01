#!/usr/bin/env bash
# Run on the Kubernetes control-plane with AWS CLI + kubectl and an EC2 IAM role
# allowed to call ecr:GetAuthorizationToken for account 113056210430.
set -euo pipefail
umask 077
AWS_REGION="${AWS_REGION:-ap-south-1}"
AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-113056210430}"
NAMESPACE="${NAMESPACE:-vscart}"
REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
PASSWORD="$(aws ecr get-login-password --region "$AWS_REGION")"
AUTH="$(printf 'AWS:%s' "$PASSWORD" | base64 | tr -d '\n')"
TMP_CONFIG="$(mktemp)"
trap 'rm -f "$TMP_CONFIG"' EXIT
chmod 600 "$TMP_CONFIG"
printf '{"auths":{"%s":{"username":"AWS","password":"%s","auth":"%s"}}}\n' \
  "$REGISTRY" "$PASSWORD" "$AUTH" > "$TMP_CONFIG"
kubectl -n "$NAMESPACE" create secret generic ecr-registry-secret \
  --type=kubernetes.io/dockerconfigjson \
  --from-file=.dockerconfigjson="$TMP_CONFIG" \
  --dry-run=client -o yaml | kubectl apply -f -
echo "ECR pull secret refreshed for namespace $NAMESPACE."
