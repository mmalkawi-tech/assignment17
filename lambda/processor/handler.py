import json
import random
import logging

logger = logging.getLogger()
logger.setLevel(logging.INFO)


def handler(event, context):
    for record in event["Records"]:
        message_id = record["messageId"]
        body = record["body"]
        receive_count = int(record["attributes"].get("ApproximateReceiveCount", 1))

        logger.info(
            f"Processing message | ID: {message_id} | Attempt: {receive_count} | Body: {body}"
        )

        # Simulate 20% random failure
        if random.random() < 0.20:
            logger.error(
                f"FAILED (simulated) | ID: {message_id} | Attempt: {receive_count}"
            )
            raise Exception(f"Simulated processing failure for message {message_id}")

        logger.info(f"SUCCESS | ID: {message_id} | Attempt: {receive_count}")

    return {"statusCode": 200, "body": f"Processed {len(event['Records'])} messages"}
