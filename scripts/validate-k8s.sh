#!/usr/bin/env bash
set -euo pipefail
kubectl kustomize k8s/overlays/production >/tmp/vscart-rendered.yaml
echo "Kustomize render succeeded: /tmp/vscart-rendered.yaml"
