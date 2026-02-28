import json
import os
import boto3

ecs = boto3.client("ecs")

CLUSTER_ARN = os.environ["CLUSTER_ARN"]
TASK_DEF_ARN = os.environ["TASK_DEF_ARN"]
SUBNET_IDS = os.environ["SUBNET_IDS"].split(",")
SECURITY_GROUP_ID = os.environ["SECURITY_GROUP_ID"]
REGION = os.environ["REGION"]


def handler(event, context):
    response = ecs.run_task(
        cluster=CLUSTER_ARN,
        taskDefinition=TASK_DEF_ARN,
        launchType="FARGATE",
        count=1,
        networkConfiguration={
            "awsvpcConfiguration": {
                "subnets": SUBNET_IDS,
                "securityGroups": [SECURITY_GROUP_ID],
                "assignPublicIp": "ENABLED",
            }
        },
    )

    tasks = response.get("tasks", [])
    failures = response.get("failures", [])

    if failures:
        return {
            "statusCode": 500,
            "headers": {
                "Content-Type": "application/json",
                "Access-Control-Allow-Origin": "*",
            },
            "body": json.dumps({
                "status": "failed",
                "region": REGION,
                "failures": [
                    {"arn": f.get("arn", ""), "reason": f.get("reason", "")}
                    for f in failures
                ],
            }),
        }

    task_arn = tasks[0]["taskArn"] if tasks else ""

    return {
        "statusCode": 200,
        "headers": {
            "Content-Type": "application/json",
            "Access-Control-Allow-Origin": "*",
        },
        "body": json.dumps({
            "status": "dispatched",
            "region": REGION,
            "taskArn": task_arn,
        }),
    }
