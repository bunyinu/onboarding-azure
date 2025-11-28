#!/usr/bin/env bash
# usage: ./setup_gpubudget_azure.sh <EXTERNAL_ID> <CALLBACK_TOKEN> <auditor|sheriff>

set -euo pipefail

if [ "$#" -ne 3 ]; then
  echo "Usage: $0 <EXTERNAL_ID> <CALLBACK_TOKEN> <auditor|sheriff>"
  exit 1
fi

EXTERNAL_ID="$1"
CALLBACK_TOKEN="$2"
MODE="$3"

CALLBACK_URL="https://api.gpubudget.com/api/v1/onboarding/azure/callback"

# TODO: replace with your multi-tenant app's Application (client) ID
GB_APP_ID="31e3b6d2-776c-49ca-8e23-bb1f449d2df1"

echo "[gpubudget] Ensuring Azure CLI is logged in..."
az account show >/dev/null 2>&1 || az login >/output

SUB_ID=$(az account show --query "id" -o tsv)
TENANT_ID=$(az account show --query "tenantId" -o tsv)

if [ -z "$SUB_ID" ] || [ -z "$TENANT_ID" ]; then
  echo "[gpubudget] Unable to determine subscription or tenant."
  exit 1
fi

if [ "$MODE" = "auditor" ]; then
  ROLE_NAME="Reader"
elif [ "$MODE" = "sheriff" ]; then
  ROLE_NAME="Contributor"
else
  echo "Unknown MODE: $MODE (expected auditor|sheriff)"
  exit 1
fi

echo "[gpubudget] Assigning $ROLE_NAME to app $GB_APP_ID on subscription $SUB_ID..."
az role assignment create \
  --assignee "$GB_APP_ID" \
  --role "$ROLE_NAME" \
  --scope "/subscriptions/$SUB_ID" >/dev/null

echo "[gpubudget] Sending onboarding callback..."
JSON=$(cat <<EOF
{
  "provider": "azure",
  "mode": "$MODE",
  "external_id": "$EXTERNAL_ID",
  "account_id": "$SUB_ID",
  "meta": {
    "tenant_id": "$TENANT_ID"
  }
}
EOF
)

curl -sS -X POST "$CALLBACK_URL" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $CALLBACK_TOKEN" \
  -d "$JSON"

echo "[gpubudget] Done."

