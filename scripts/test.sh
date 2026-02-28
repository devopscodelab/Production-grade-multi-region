#!/usr/bin/env bash
set -euo pipefail

# ===========================================================================
# Automated Deployment Test Script
# ===========================================================================
# Prerequisites: aws cli, curl, jq
#
# Usage:
#   cd terraform
#   terraform output -json > /tmp/tf_outputs.json
#   export COGNITO_USER_POOL_ID=$(jq -r '.cognito_user_pool_id.value' /tmp/tf_outputs.json)
#   export COGNITO_CLIENT_ID=$(jq -r '.cognito_app_client_id.value' /tmp/tf_outputs.json)
#   export API_URL_US=$(jq -r '.api_base_url_us_east_1.value' /tmp/tf_outputs.json)
#   export API_URL_EU=$(jq -r '.api_base_url_eu_west_1.value' /tmp/tf_outputs.json)
#   export TEST_EMAIL=$(jq -r '.test_user_email.value' /tmp/tf_outputs.json)
#   export TEST_PASSWORD=$(terraform output -raw test_user_password)
#   bash scripts/test.sh
# ===========================================================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

PASS=0
FAIL=0

check_var() {
  if [ -z "${!1:-}" ]; then
    echo -e "${RED}ERROR: $1 is not set${NC}"
    exit 1
  fi
}

check_var COGNITO_USER_POOL_ID
check_var COGNITO_CLIENT_ID
check_var API_URL_US
check_var API_URL_EU
check_var TEST_EMAIL
check_var TEST_PASSWORD

echo "============================================================"
echo "  AWS DevOps Assessment – Deployment Test"
echo "============================================================"

# -----------------------------------------------------------------------
# Step 1: Authenticate with Cognito
# -----------------------------------------------------------------------
echo ""
echo -e "${YELLOW}[1/3] Authenticating with Cognito (us-east-1)...${NC}"

AUTH_RESULT=$(aws cognito-idp initiate-auth \
  --region us-east-1 \
  --client-id "$COGNITO_CLIENT_ID" \
  --auth-flow USER_PASSWORD_AUTH \
  --auth-parameters "USERNAME=${TEST_EMAIL},PASSWORD=${TEST_PASSWORD}" \
  2>&1) || true

# Handle NEW_PASSWORD_REQUIRED challenge
if echo "$AUTH_RESULT" | jq -e '.ChallengeName == "NEW_PASSWORD_REQUIRED"' > /dev/null 2>&1; then
  echo "  Responding to NEW_PASSWORD_REQUIRED challenge..."
  SESSION=$(echo "$AUTH_RESULT" | jq -r '.Session')
  AUTH_RESULT=$(aws cognito-idp respond-to-auth-challenge \
    --region us-east-1 \
    --client-id "$COGNITO_CLIENT_ID" \
    --challenge-name NEW_PASSWORD_REQUIRED \
    --session "$SESSION" \
    --challenge-responses "USERNAME=${TEST_EMAIL},NEW_PASSWORD=${TEST_PASSWORD}")
fi

TOKEN=$(echo "$AUTH_RESULT" | jq -r '.AuthenticationResult.IdToken // empty')

if [ -z "$TOKEN" ]; then
  echo -e "${RED}  FAILED to obtain JWT token${NC}"
  echo "$AUTH_RESULT"
  exit 1
fi

echo -e "${GREEN}  JWT obtained successfully (length=${#TOKEN})${NC}"

# -----------------------------------------------------------------------
# Step 2: Call /greet concurrently in both regions
# -----------------------------------------------------------------------
echo ""
echo -e "${YELLOW}[2/3] Calling GET /greet concurrently in both regions...${NC}"

GREET_US_FILE=$(mktemp)
GREET_EU_FILE=$(mktemp)
GREET_US_TIME_FILE=$(mktemp)
GREET_EU_TIME_FILE=$(mktemp)

call_greet() {
  local url="$1"
  local outfile="$2"
  local timefile="$3"
  local start end
  start=$(date +%s%3N)
  HTTP_CODE=$(curl -s -o "$outfile" -w "%{http_code}" \
    -H "Authorization: Bearer ${TOKEN}" \
    "${url}/greet" 2>/dev/null) || true
  end=$(date +%s%3N)
  echo "$((end - start))" > "$timefile"
  echo "$HTTP_CODE" >> "$timefile"
}

call_greet "$API_URL_US" "$GREET_US_FILE" "$GREET_US_TIME_FILE" &
PID_GREET_US=$!

call_greet "$API_URL_EU" "$GREET_EU_FILE" "$GREET_EU_TIME_FILE" &
PID_GREET_EU=$!

wait $PID_GREET_US $PID_GREET_EU

check_response() {
  local label="$1"
  local expected_region="$2"
  local outfile="$3"
  local timefile="$4"

  local latency http_code actual_region
  latency=$(head -1 "$timefile")
  http_code=$(tail -1 "$timefile")
  actual_region=$(jq -r '.region // empty' "$outfile" 2>/dev/null || echo "")

  if [ "$http_code" = "200" ] && [ "$actual_region" = "$expected_region" ]; then
    echo -e "  ${GREEN}[PASS]${NC} $label: HTTP $http_code (${latency}ms) region=$actual_region"
    PASS=$((PASS + 1))
  else
    echo -e "  ${RED}[FAIL]${NC} $label: HTTP $http_code (${latency}ms) region=$actual_region (expected $expected_region)"
    [ -s "$outfile" ] && echo "        Response: $(cat "$outfile")"
    FAIL=$((FAIL + 1))
  fi
}

check_response "/greet us-east-1" "us-east-1" "$GREET_US_FILE" "$GREET_US_TIME_FILE"
check_response "/greet eu-west-1" "eu-west-1" "$GREET_EU_FILE" "$GREET_EU_TIME_FILE"

# -----------------------------------------------------------------------
# Step 3: Call /dispatch concurrently in both regions
# -----------------------------------------------------------------------
echo ""
echo -e "${YELLOW}[3/3] Calling POST /dispatch concurrently in both regions...${NC}"

DISPATCH_US_FILE=$(mktemp)
DISPATCH_EU_FILE=$(mktemp)
DISPATCH_US_TIME_FILE=$(mktemp)
DISPATCH_EU_TIME_FILE=$(mktemp)

call_dispatch() {
  local url="$1"
  local outfile="$2"
  local timefile="$3"
  local start end
  start=$(date +%s%3N)
  HTTP_CODE=$(curl -s -o "$outfile" -w "%{http_code}" \
    -X POST \
    -H "Authorization: Bearer ${TOKEN}" \
    -H "Content-Type: application/json" \
    "${url}/dispatch" 2>/dev/null) || true
  end=$(date +%s%3N)
  echo "$((end - start))" > "$timefile"
  echo "$HTTP_CODE" >> "$timefile"
}

call_dispatch "$API_URL_US" "$DISPATCH_US_FILE" "$DISPATCH_US_TIME_FILE" &
PID_DISPATCH_US=$!

call_dispatch "$API_URL_EU" "$DISPATCH_EU_FILE" "$DISPATCH_EU_TIME_FILE" &
PID_DISPATCH_EU=$!

wait $PID_DISPATCH_US $PID_DISPATCH_EU

check_dispatch() {
  local label="$1"
  local expected_region="$2"
  local outfile="$3"
  local timefile="$4"

  local latency http_code actual_region status
  latency=$(head -1 "$timefile")
  http_code=$(tail -1 "$timefile")
  actual_region=$(jq -r '.region // empty' "$outfile" 2>/dev/null || echo "")
  status=$(jq -r '.status // empty' "$outfile" 2>/dev/null || echo "")

  if [ "$http_code" = "200" ] && [ "$actual_region" = "$expected_region" ] && [ "$status" = "dispatched" ]; then
    echo -e "  ${GREEN}[PASS]${NC} $label: HTTP $http_code (${latency}ms) region=$actual_region status=$status"
    PASS=$((PASS + 1))
  else
    echo -e "  ${RED}[FAIL]${NC} $label: HTTP $http_code (${latency}ms) region=$actual_region status=$status (expected $expected_region)"
    [ -s "$outfile" ] && echo "        Response: $(cat "$outfile")"
    FAIL=$((FAIL + 1))
  fi
}

check_dispatch "/dispatch us-east-1" "us-east-1" "$DISPATCH_US_FILE" "$DISPATCH_US_TIME_FILE"
check_dispatch "/dispatch eu-west-1" "eu-west-1" "$DISPATCH_EU_FILE" "$DISPATCH_EU_TIME_FILE"

# -----------------------------------------------------------------------
# Cleanup temp files
# -----------------------------------------------------------------------
rm -f "$GREET_US_FILE" "$GREET_EU_FILE" "$GREET_US_TIME_FILE" "$GREET_EU_TIME_FILE"
rm -f "$DISPATCH_US_FILE" "$DISPATCH_EU_FILE" "$DISPATCH_US_TIME_FILE" "$DISPATCH_EU_TIME_FILE"

# -----------------------------------------------------------------------
# Summary
# -----------------------------------------------------------------------
echo ""
echo "============================================================"
echo -e "  Results: ${GREEN}$PASS passed${NC}, ${RED}$FAIL failed${NC}"
echo "============================================================"

if [ "$FAIL" -gt 0 ]; then
  exit 1
fi

echo -e "${GREEN}All tests passed!${NC}"
exit 0
