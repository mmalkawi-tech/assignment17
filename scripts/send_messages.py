"""Send 100 test messages to the main SQS queue."""
import argparse
import json
import time
import boto3

sqs = boto3.client("sqs", region_name="us-east-1")


def send_messages(queue_url: str, count: int = 100) -> None:
    print(f"Sending {count} messages to {queue_url} ...")
    batch, total_ok, total_fail = [], 0, 0

    for i in range(1, count + 1):
        batch.append(
            {
                "Id": str(i),
                "MessageBody": json.dumps(
                    {"messageNumber": i, "payload": f"Test message {i}", "ts": time.time()}
                ),
            }
        )

        if len(batch) == 10:
            resp = sqs.send_message_batch(QueueUrl=queue_url, Entries=batch)
            ok = len(resp.get("Successful", []))
            fail = len(resp.get("Failed", []))
            total_ok += ok
            total_fail += fail
            print(f"  Batch {i // 10}: {ok} sent, {fail} failed")
            batch = []

    print(f"\nDone. {total_ok} sent successfully, {total_fail} failed.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Send test messages to SQS")
    parser.add_argument("--queue-url", required=True, help="SQS main-queue URL")
    parser.add_argument("--count", type=int, default=100, help="Number of messages")
    args = parser.parse_args()
    send_messages(args.queue_url, args.count)
