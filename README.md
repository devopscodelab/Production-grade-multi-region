# AWS DevOps Skill Assessment – Multi-Region Infrastructure

> **Unleash live** take-home assessment: Production-grade multi-region AWS infrastructure deployed with Terraform.

## Architecture

```
                              ┌──────────────────────────────────┐
                              │       us-east-1 (N. Virginia)    │
                              │                                  │
                              │   ┌────────────────────────┐     │
                              │   │  Cognito User Pool     │     │
                              │   │  + App Client          │     │
                              │   │  + Test User           │     │
                              │   └──────────┬─────────────┘     │
                              └──────────────┼──────────────────-┘
                                             │ JWT Auth
                      ┌──────────────────────┴──────────────────────┐
                      ▼                                              ▼
 ┌─────────────────────────────────┐     ┌─────────────────────────────────┐
 │  us-east-1                      │     │  eu-west-1                      │
 │                                 │     │                                 │
 │  ┌───────────────────────────┐  │     │  ┌───────────────────────────┐  │
 │  │  API Gateway (HTTP)       │  │     │  │  API Gateway (HTTP)       │  │
 │  │  GET /greet   → Lambda    │  │     │  │  GET /greet   → Lambda    │  │
 │  │  POST /dispatch → Lambda  │  │     │  │  POST /dispatch → Lambda  │  │
 │  │  (Cognito JWT Authorizer) │  │     │  │  (Cognito JWT Authorizer) │  │
 │  └───────────────────────────┘  │     │  └───────────────────────────┘  │
 │                                 │     │                                 │
 │  Lambda: Greeter                │     │  Lambda: Greeter                │
 │  ├─ PutItem → DynamoDB          │     │  ├─ PutItem → DynamoDB          │
 │  └─ Publish → SNS (us-east-1)  │     │  └─ Publish → SNS (us-east-1)  │
 │                                 │     │                                 │
 │  Lambda: Dispatcher             │     │  Lambda: Dispatcher             │
 │  └─ RunTask → ECS Fargate      │     │  └─ RunTask → ECS Fargate      │
 │                                 │     │                                 │
 │  DynamoDB: GreetingLogs         │     │  DynamoDB: GreetingLogs         │
 │  (on-demand, pk/sk)             │     │  (on-demand, pk/sk)             │
 │                                 │     │                                 │
 │  ECS Cluster (Fargate)          │     │  ECS Cluster (Fargate)          │
 │  └─ Task: amazon/aws-cli       │     │  └─ Task: amazon/aws-cli       │
 │     └─ Publish → SNS           │     │     └─ Publish → SNS           │
 │                                 │     │                                 │
 │  VPC                            │     │  VPC                            │
 │  ├─ Public Subnet A             │     │  ├─ Public Subnet A             │
 │  ├─ Public Subnet B             │     │  ├─ Public Subnet B             │
 │  ├─ Internet Gateway            │     │  ├─ Internet Gateway            │
 │  └─ No NAT Gateway             │     │  └─ No NAT Gateway             │
 └─────────────────────────────────┘     └─────────────────────────────────┘
                      │                                              │
                      └──────────────────┬───────────────────────────┘
                                         ▼
                          ┌────────────────────────────┐
                          │  SNS Verification Topic    │
                          │  (Cross-account us-east-1) │
                          │  Account: 637226132752     │
                          └────────────────────────────┘
```

## Multi-Region Provider Strategy

Terraform uses **aliased providers** to deploy identical stacks in two regions:

```hcl
provider "aws" { region = "us-east-1"; alias = "us_east_1" }
provider "aws" { region = "eu-west-1"; alias = "eu_west_1" }
```

Each module is instantiated **twice** (once per region) with the appropriate provider. The Cognito module is deployed **only in us-east-1**; both API Gateways reference the same User Pool ARN for JWT validation.

## Project Structure

```
terraform/
├── main.tf                              # Root – providers, modules
├── variables.tf                         # Input variables
├── outputs.tf                           # Stack outputs
├── versions.tf                          # Provider version constraints
├── terraform.tfvars.example             # Example variable values
├── modules/
│   ├── network/                         # VPC, subnets, IGW, route tables
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── dynamodb/                        # GreetingLogs table (pk/sk)
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── cognito/                         # User Pool, Client, Test User
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── lambda_greeter/                  # Greeter Lambda + IAM
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   ├── outputs.tf
│   │   └── src/index.py                 # Greeter handler
│   ├── api_gateway/                     # HTTP API + JWT Authorizer + routes
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   └── ecs_dispatcher/                  # ECS Cluster + Task Def + Dispatcher Lambda
│       ├── main.tf
│       ├── variables.tf
│       ├── outputs.tf
│       └── src/index.py                 # Dispatcher handler
├── scripts/
│   ├── test.sh                          # Automated test (auth + call + assert)
│   ├── get_token.sh                     # Get JWT from Cognito
│   └── destroy.sh                       # Tear down all infrastructure
└── .github/
    └── workflows/
        └── ci.yml                       # CI: fmt, validate, tfsec, checkov
```

## Prerequisites

- [Terraform](https://www.terraform.io/downloads) >= 1.6.0
- [AWS CLI v2](https://aws.amazon.com/cli/) configured with credentials
- `jq` (for test script JSON parsing)
- `curl` (for test script API calls)

## Quick Start

### 1. Configure

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your email and repo URL:
#   email    = "you@example.com"
#   repo_url = "https://github.com/youruser/aws-assessment"
```

### 2. Deploy

```bash
terraform init
terraform plan
terraform apply
```

This deploys resources to **both** `us-east-1` and `eu-west-1` in a single apply.

### 3. Get Test Credentials

```bash
# Get the auto-generated password
terraform output -raw test_user_password

# Get other outputs
terraform output api_base_url_us_east_1
terraform output api_base_url_eu_west_1
terraform output cognito_user_pool_id
terraform output cognito_app_client_id
```

### 4. Get JWT Token

```bash
export COGNITO_CLIENT_ID=$(terraform output -raw cognito_app_client_id)
export TEST_EMAIL=$(terraform output -raw test_user_email)
export TEST_PASSWORD=$(terraform output -raw test_user_password)

TOKEN=$(bash scripts/get_token.sh)
echo "$TOKEN"
```

### 5. Run Tests

```bash
export COGNITO_USER_POOL_ID=$(terraform output -raw cognito_user_pool_id)
export COGNITO_CLIENT_ID=$(terraform output -raw cognito_app_client_id)
export API_URL_US=$(terraform output -raw api_base_url_us_east_1)
export API_URL_EU=$(terraform output -raw api_base_url_eu_west_1)
export TEST_EMAIL=$(terraform output -raw test_user_email)
export TEST_PASSWORD=$(terraform output -raw test_user_password)

bash scripts/test.sh
```

The test script:
1. Authenticates with Cognito and obtains a JWT
2. Concurrently calls `GET /greet` in both regions
3. Concurrently calls `POST /dispatch` in both regions
4. Asserts region in response matches expected region
5. Prints latencies per request
6. Exits non-zero on any failure

### 6. Destroy

```bash
bash scripts/destroy.sh
# or
terraform destroy
```

**Important:** Destroy immediately after testing to avoid ongoing AWS charges.

## SNS Verification

Both Lambda and ECS tasks publish to:
```
arn:aws:sns:us-east-1:637226132752:Candidate-Verification-Topic
```

### Lambda Greeter Payload
```json
{
  "email": "your_email@example.com",
  "source": "Lambda",
  "region": "us-east-1",
  "repo": "https://github.com/{user}/aws-assessment"
}
```

### ECS Fargate Payload
```json
{
  "email": "your_email@example.com",
  "source": "ECS",
  "region": "us-east-1",
  "repo": "https://github.com/{user}/aws-assessment"
}
```

The `region` field always reflects the **executing region** (either `us-east-1` or `eu-west-1`). All SNS publishes target the topic in `us-east-1` (cross-region).

## CI/CD Pipeline

`.github/workflows/ci.yml` runs on push/PR to `main`:

| Stage | Tool | Purpose |
|-------|------|---------|
| Format | `terraform fmt -check` | Enforce consistent formatting |
| Validate | `terraform validate` | Check syntax and internal consistency |
| Security Scan | `tfsec` | Static analysis for security misconfigurations |
| Security Scan | `checkov` | Additional IaC security checks |

**Note:** CI does NOT apply infrastructure (no AWS credentials needed). It only lints, validates, and scans.

## Cost Considerations

This architecture is designed to minimize costs:

| Resource | Cost Strategy |
|----------|---------------|
| **NAT Gateway** | Not used. Fargate tasks run in public subnets with `assignPublicIp=ENABLED` |
| **DynamoDB** | `PAY_PER_REQUEST` (on-demand) – zero cost when idle |
| **Lambda** | Pay-per-invocation, 128 MB memory |
| **ECS Fargate** | Minimal CPU/memory (256/512), tasks exit immediately after SNS publish |
| **CloudWatch** | 7-day log retention |
| **API Gateway** | HTTP API (cheaper than REST API) |

**Estimated cost for testing:** < $1 USD. Destroy immediately after testing.

## Architecture Choices

- **Aliased Providers over Workspaces:** Each region is a separate module instantiation via `provider.alias`, not a separate workspace. This keeps the entire multi-region stack in a single `terraform apply`, making it easier to reason about cross-region dependencies (e.g., Cognito in us-east-1 referenced by both API Gateways).
- **HTTP API Gateway (v2) over REST API (v1):** HTTP APIs are up to 70% cheaper, have lower latency, and natively support JWT authorizers without needing a custom Lambda authorizer. REST API's extra features (usage plans, API keys, request validation) are unnecessary here.
- **Cognito in us-east-1 Only:** A single User Pool serves both regions. JWT validation is stateless — the API Gateway in eu-west-1 validates tokens using the JWKS endpoint from us-east-1. No need to replicate the User Pool.
- **ECS Fargate over EC2:** No servers to manage, no idle capacity to pay for. The SNS publisher task runs for seconds and exits. Fargate's per-second billing makes this nearly free.
- **`amazon/aws-cli` Container Image:** Instead of building and pushing a custom Docker image to ECR (which adds complexity and an ECR registry per region), the ECS task uses the public `amazon/aws-cli` image with an inline `sns publish` command. Zero build step, zero ECR cost.
- **DynamoDB On-Demand (PAY_PER_REQUEST):** No capacity planning needed. The table costs nothing when idle and auto-scales under load. Provisioned mode would require predicting RCU/WCU for a table that's only used during testing.
- **Composite Key (pk + sk):** The DynamoDB table uses a partition key + sort key schema. This allows efficient queries by user (pk) across time-ordered entries (sk), and is the standard pattern for event/log-style tables.
- **`random_password` for Test User:** Terraform generates a strong password automatically and exposes it as a sensitive output. No hardcoded credentials in code or tfvars.

## Tradeoffs

| Decision | Benefit | Tradeoff |
|----------|---------|----------|
| Public subnets + no NAT Gateway | ~$65/month savings per region | ECS tasks get public IPs; in production you'd use private subnets + NAT or VPC endpoints |
| Single Cognito in us-east-1 | Simpler user management, single source of truth | eu-west-1 JWT validation depends on us-east-1 JWKS endpoint availability (acceptable — Cognito has 99.99% SLA) |
| `amazon/aws-cli` container | No ECR, no Docker build, no image lifecycle | Pulls ~150MB image on every task run; a custom lightweight image would be faster but adds build complexity |
| CI-only pipeline (no apply) | No AWS credentials in CI, no risk of accidental deployments | Infrastructure changes require manual `terraform apply` from a developer machine |
| 7-day CloudWatch log retention | Low storage cost | Logs older than 7 days are lost; production would use 30-90 days or export to S3 |
| Inline Lambda code (zip from source) | No build toolchain, no S3 bucket for artifacts | Large Lambda codebases would need a proper CI/CD pipeline with S3-backed deployments |
| `assignPublicIp = ENABLED` on Fargate | Avoids NAT Gateway entirely | Tasks are reachable from the internet (mitigated by security group: no inbound rules, egress 443 only) |

## Security Notes

- **IAM Least Privilege:** Every Lambda and ECS task has its own IAM role scoped to exactly the actions it needs. The greeter Lambda can only `PutItem` on its DynamoDB table and `Publish` to the specific SNS topic ARN. The dispatcher Lambda can only `RunTask` on its specific task definition and `PassRole` to the ECS execution/task roles. ECS tasks can only `Publish` to the SNS topic.
- **No Wildcard Resources:** All IAM policies reference specific resource ARNs — no `Resource: "*"` anywhere in the stack.
- **Security Groups – Egress Only:** ECS tasks allow outbound HTTPS (443) only. Zero inbound rules. No SSH, no HTTP, no open ports.
- **JWT Authentication on All Endpoints:** Every API Gateway route requires a valid Cognito JWT. Unauthenticated requests receive a 401 before reaching any Lambda.
- **Sensitive Outputs:** The test user password is marked `sensitive = true` in Terraform outputs and never appears in plan/apply logs. It's only retrievable via `terraform output -raw test_user_password`.
- **No Hardcoded Secrets:** No credentials in source code, no `.env` files, no plaintext passwords. The only secret is generated at apply time by `random_password`.
- **Public Subnet Exposure (Accepted Risk):** ECS tasks run in public subnets with public IPs. This is acceptable for a short-lived assessment workload but would not pass a production security review. The mitigation: security groups block all inbound traffic, and the containers exit within seconds.
- **Cross-Account SNS:** The IAM policy explicitly allows `sns:Publish` only to the specific assessment topic ARN. The cross-account permission is granted on the topic's resource policy (managed by the assessment provider).

## What I Would Improve With More Time

- **Private Subnets + VPC Endpoints:** Move ECS tasks to private subnets with VPC endpoints for ECR, CloudWatch Logs, and SNS. Eliminates public IP exposure entirely. Would add ~$7/month per endpoint per region but is the production-correct approach.
- **Custom ECS Container Image:** Build a minimal Alpine-based container (~5MB) that does the SNS publish, push to ECR, and reference the ECR image in the task definition. Faster cold starts, smaller attack surface, no dependency on Docker Hub availability.
- **Terraform Remote State:** Add an S3 backend with DynamoDB state locking. Currently state is local, which doesn't support team collaboration or CI/CD apply workflows.
- **Monitoring & Alerting:** CloudWatch alarms on Lambda errors, ECS task failures, API Gateway 5xx rates, and DynamoDB throttling. SNS notifications to an ops channel when thresholds are breached.
- **API Gateway Custom Domain + ACM:** Add Route 53 hosted zones, ACM certificates, and custom domain names for both regional API Gateways. Enable latency-based routing so clients automatically hit the nearest region.
- **WAF on API Gateway:** Attach AWS WAF with rate limiting and geo-blocking rules. Currently the API is open to the internet (behind JWT auth, but no DDoS protection beyond API Gateway's built-in throttling).
- **Automated Integration Tests in CI:** Add a `test` job to the GitHub Actions pipeline that deploys to a staging environment, runs `test.sh`, asserts all 4 SNS messages were published, and tears down. Requires AWS credentials in CI (which the current pipeline intentionally avoids).
- **DynamoDB Global Tables:** Replace per-region independent tables with a single Global Table replicated across both regions. Provides cross-region read consistency and disaster recovery for the greeting logs.
- **Lambda Layers:** Extract shared Python dependencies (boto3 config, logging setup, response formatting) into a Lambda Layer to reduce code duplication between greeter and dispatcher.
- **Terraform Modules Registry:** Publish the modules to a private Terraform registry for reuse across projects, with proper versioning and changelogs.

## Troubleshooting

### "NEW_PASSWORD_REQUIRED" on first auth
The test script handles this automatically by responding to the challenge with the same password. If using manual `aws cognito-idp` commands, respond to the challenge:
```bash
aws cognito-idp respond-to-auth-challenge \
  --client-id $CLIENT_ID \
  --challenge-name NEW_PASSWORD_REQUIRED \
  --session "$SESSION" \
  --challenge-responses "USERNAME=$EMAIL,NEW_PASSWORD=$PASSWORD"
```

### ECS task fails to start
- Check CloudWatch logs at `/ecs/<project-name>-<region>`
- Verify the security group allows outbound HTTPS (443)
- Confirm subnets are public with auto-assign public IP

### Lambda timeout
- Default timeout is 15s (greeter) and 30s (dispatcher)
- Check CloudWatch logs at `/aws/lambda/<function-name>`

### Cross-region SNS publish fails
- SNS topic is in `us-east-1` – Lambda and ECS both specify `--region us-east-1` for the publish call
- Verify IAM policy allows `sns:Publish` on the specific topic ARN
