#!/usr/bin/env bash
# Usage: export DUCKDNS_TOKEN in your shell, then ./scripts/update-duckdns.sh your-subdomain
# Do not commit the token. DuckDNS updates the A record to this machine's public IPv4.
set -euo pipefail
DOMAIN="${1:?Usage: $0 your-subdomain}"
: "${DUCKDNS_TOKEN:?Export DUCKDNS_TOKEN in your shell; do not commit it}"
RESPONSE="$(printf 'url = "https://www.duckdns.org/update?domains=%s&token=%s&ip="\n' "$DOMAIN" "$DUCKDNS_TOKEN" | curl --config - --silent --show-error)"
[ "$RESPONSE" = "OK" ] && echo "DuckDNS updated for ${DOMAIN}.duckdns.org" || { echo "$RESPONSE"; exit 1; }
