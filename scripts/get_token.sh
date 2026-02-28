#!/usr/bin/env bash
set -euo pipefail

# ===========================================================================
# Get Cognito JWT Token
# ===========================================================================
# Usage:
#   export COGNITO_CLIENT_ID="..."
#   export TEST_EMAIL="..."
#   export TEST_PASSWORD="..."
#   bash scripts/get_token.sh
# ===========================================================================

check_var() {
  if [ -z "${!1:-}" ]; then
    echo "ERROR: $1 is not set" >&2
    exit 1
  fi
}

check_var COGNITO_CLIENT_ID
check_var TEST_EMAIL
check_var TEST_PASSWORD

AUTH_RESULT=$(aws cognito-idp initiate-auth \
  --region us-east-1 \
  --client-id "$COGNITO_CLIENT_ID" \
  --auth-flow USER_PASSWORD_AUTH \
  --auth-parameters "USERNAME=${TEST_EMAIL},PASSWORD=${TEST_PASSWORD}" \
  2>&1)

# Handle NEW_PASSWORD_REQUIRED challenge
if echo "$AUTH_RESULT" | jq -e '.ChallengeName == "NEW_PASSWORD_REQUIRED"' > /dev/null 2>&1; then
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
  echo "ERROR: Failed to obtain token" >&2
  echo "$AUTH_RESULT" >&2
  exit 1
fi

echo "$TOKEN"
