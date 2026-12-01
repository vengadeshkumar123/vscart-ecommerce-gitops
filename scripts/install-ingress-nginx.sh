#!/usr/bin/env bash
# Review existing ingress controllers before running. This installs ingress-nginx
# with host networking so HTTP-01 validation can reach the worker on public ports 80/443.
set -euo pipefail
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm repo update
helm upgrade --install ingress-nginx ingress-nginx/ingress-nginx \
  --namespace ingress-nginx --create-namespace \
  --set controller.kind=DaemonSet \
  --set controller.hostNetwork=true \
  --set controller.service.enabled=false \
  --set controller.ingressClassResource.name=nginx \
  --set controller.ingressClassResource.default=true
kubectl -n ingress-nginx rollout status daemonset/ingress-nginx-controller --timeout=5m
