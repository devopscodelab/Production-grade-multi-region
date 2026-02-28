import json
import os
import uuid
import time
import boto3

dynamodb = boto3.resource("dynamodb")
sns = boto3.client("sns", region_name="us-east-1")

TABLE_NAME = os.environ["TABLE_NAME"]
SNS_TOPIC_ARN = os.environ["SNS_TOPIC_ARN"]
REGION = os.environ["REGION"]
EMAIL = os.environ["EMAIL"]
REPO_URL = os.environ["REPO_URL"]


def handler(event, context):
    start_ms = int(time.time() * 1000)
    request_id = str(uuid.uuid4())

    claims = {}
    if event.get("requestContext", {}).get("authorizer", {}).get("jwt", {}).get("claims"):
        claims = event["requestContext"]["authorizer"]["jwt"]["claims"]
    user_email = claims.get("email", EMAIL)

    table = dynamodb.Table(TABLE_NAME)
    table.put_item(
        Item={
            "pk": f"GREET#{REGION}",
            "sk": request_id,
            "requestId": request_id,
            "timestamp": int(time.time()),
            "region": REGION,
            "email": user_email,
            "endpoint": "/greet",
            "message": f"Hello from {REGION}",
        }
    )

    sns.publish(
        TopicArn=SNS_TOPIC_ARN,
        Message=json.dumps({
            "email": EMAIL,
            "source": "Lambda",
            "region": REGION,
            "repo": REPO_URL,
        }),
        Subject=f"Candidate Verification - Lambda - {REGION}",
    )

    latency_ms = int(time.time() * 1000) - start_ms

    return {
        "statusCode": 200,
        "headers": {
            "Content-Type": "application/json",
            "Access-Control-Allow-Origin": "*",
        },
        "body": json.dumps({
            "message": f"Hello from {REGION}",
            "region": REGION,
            "requestId": request_id,
            "latencyMs": latency_ms,
        }),
    }
