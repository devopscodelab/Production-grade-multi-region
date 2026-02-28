#!/usr/bin/env bash
set -euo pipefail

echo "============================================================"
echo "  Destroying AWS Infrastructure (both regions)"
echo "============================================================"
echo ""

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR/.."

echo "[1/3] Initializing Terraform..."
terraform init -input=false

echo ""
echo "[2/3] Running terraform destroy..."
terraform destroy -auto-approve

echo ""
echo "[3/3] Done. All infrastructure has been removed."
echo ""
echo "============================================================"
echo "  Teardown complete. No ongoing AWS charges."
echo "============================================================"
