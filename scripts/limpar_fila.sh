#!/usr/bin/env bash
set -euo pipefail
export AWS_ACCESS_KEY_ID=x AWS_SECRET_ACCESS_KEY=x AWS_DEFAULT_REGION=us-east-1
EP=${SQS_ENDPOINT:-http://localhost:9324}
QURL=$(aws sqs get-queue-url --queue-name guias --endpoint-url "$EP" --query QueueUrl --output text)
aws sqs purge-queue --queue-url "$QURL" --endpoint-url "$EP"
echo "fila guias esvaziada"
