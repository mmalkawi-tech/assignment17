"""Replay messages from the DLQ back to the main queue."""
import argparse
import boto3

sqs = boto3.client("sqs", region_name="us-east-1")


def replay(dlq_url: str, main_queue_url: str, max_messages: int | None = None) -> int:
    print(f"Replaying DLQ messages from:\n  {dlq_url}\nback to:\n  {main_queue_url}\n")
    replayed = 0

    while True:
        resp = sqs.receive_message(
            QueueUrl=dlq_url,
            MaxNumberOfMessages=10,
            WaitTimeSeconds=2,
            AttributeNames=["All"],
        )
        messages = resp.get("Messages", [])
        if not messages:
            print(f"No more messages in DLQ. Total replayed: {replayed}")
            break

        for msg in messages:
            sqs.send_message(QueueUrl=main_queue_url, MessageBody=msg["Body"])
            sqs.delete_message(QueueUrl=dlq_url, ReceiptHandle=msg["ReceiptHandle"])
            replayed += 1
            print(f"  Replayed {replayed}: {msg['MessageId']}")

            if max_messages and replayed >= max_messages:
                print(f"Reached limit of {max_messages}. Stopping.")
                return replayed

    return replayed


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Replay DLQ messages to main queue")
    parser.add_argument("--dlq-url", required=True, help="DLQ URL")
    parser.add_argument("--main-queue-url", required=True, help="Main queue URL")
    parser.add_argument("--max-messages", type=int, default=None, help="Max to replay")
    args = parser.parse_args()

    total = replay(args.dlq_url, args.main_queue_url, args.max_messages)
    print(f"\nReplay complete. {total} messages moved back to main queue.")
