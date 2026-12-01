#!/usr/bin/env bash
set -euo pipefail
helm repo add jetstack https://charts.jetstack.io
helm repo update
helm upgrade --install cert-manager jetstack/cert-manager \
  --namespace cert-manager --create-namespace \
  --set crds.enabled=true
kubectl -n cert-manager rollout status deployment/cert-manager --timeout=5m
kubectl -n cert-manager rollout status deployment/cert-manager-webhook --timeout=5m
kubectl -n cert-manager rollout status deployment/cert-manager-cainjector --timeout=5m
kubectl apply -f k8s/platform/cert-manager/cluster-issuer-staging.yaml
kubectl apply -f k8s/platform/cert-manager/cluster-issuer.yaml
