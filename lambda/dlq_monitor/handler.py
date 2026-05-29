import json
import logging
import os
import boto3

logger = logging.getLogger()
logger.setLevel(logging.INFO)

sns = boto3.client("sns")
SNS_TOPIC_ARN = os.environ["SNS_TOPIC_ARN"]


def handler(event, context):
    records = event["Records"]
    logger.info(f"DLQ Monitor triggered | {len(records)} failed messages received")

    failure_details = []

    for record in records:
        message_id = record["messageId"]
        body = record["body"]
        attrs = record["attributes"]
        receive_count = attrs.get("ApproximateReceiveCount", "unknown")
        sent_ts = attrs.get("SentTimestamp", "unknown")

        logger.error(
            f"DEAD LETTER | ID: {message_id} | ReceiveCount: {receive_count} "
            f"| SentTimestamp: {sent_ts} | Body: {body}"
        )

        failure_details.append(
            {
                "messageId": message_id,
                "body": body,
                "receiveCount": receive_count,
                "sentTimestamp": sent_ts,
            }
        )

    # Analyze failure pattern
    logger.info(
        f"Failure analysis: {len(records)} messages exhausted all 3 retry attempts"
    )

    # Send SNS alert
    alert = {
        "summary": f"{len(records)} messages failed all retries and landed in DLQ",
        "totalFailed": len(records),
        "failures": failure_details,
    }

    sns.publish(
        TopicArn=SNS_TOPIC_ARN,
        Subject=f"[DLQ ALERT] {len(records)} messages failed processing",
        Message=json.dumps(alert, indent=2),
    )

    logger.info(f"SNS alert sent for {len(records)} DLQ messages")
    return {"statusCode": 200, "processed": len(records)}
