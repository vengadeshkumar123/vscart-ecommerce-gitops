#!/usr/bin/env bash
set -euo pipefail
AWS_REGION="${AWS_REGION:-ap-south-1}"
for REPO in vscart-frontend vscart-backend; do
  if aws ecr describe-repositories --repository-names "$REPO" --region "$AWS_REGION" >/dev/null 2>&1; then
    echo "ECR repository already exists: $REPO"
  else
    aws ecr create-repository --repository-name "$REPO" --image-tag-mutability IMMUTABLE --image-scanning-configuration scanOnPush=true --region "$AWS_REGION"
  fi
done
