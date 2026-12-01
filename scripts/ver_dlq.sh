#!/usr/bin/env bash
set -euo pipefail
export AWS_ACCESS_KEY_ID=x AWS_SECRET_ACCESS_KEY=x AWS_DEFAULT_REGION=us-east-1
EP=${SQS_ENDPOINT:-http://localhost:9324}
DLQ_URL=$(aws sqs get-queue-url --queue-name guias-dlq --endpoint-url "$EP" --query QueueUrl --output text)
aws sqs receive-message --queue-url "$DLQ_URL" --attribute-names All --max-number-of-messages 10 \
  --endpoint-url "$EP"
