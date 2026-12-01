#!/usr/bin/env bash
set -euo pipefail
export AWS_ACCESS_KEY_ID=x AWS_SECRET_ACCESS_KEY=x AWS_DEFAULT_REGION=us-east-1
EP=${SQS_ENDPOINT:-http://localhost:9324}

aws sqs create-queue --queue-name guias-dlq --endpoint-url "$EP"
DLQ_URL=$(aws sqs get-queue-url --queue-name guias-dlq --endpoint-url "$EP" --query QueueUrl --output text)
DLQ_ARN=$(aws sqs get-queue-attributes --queue-url "$DLQ_URL" --attribute-names QueueArn \
  --endpoint-url "$EP" --query Attributes.QueueArn --output text)

QURL=$(aws sqs get-queue-url --queue-name guias --endpoint-url "$EP" --query QueueUrl --output text)
REDRIVE=redrive.json
cat > "$REDRIVE" <<EOF
{"RedrivePolicy": "{\"deadLetterTargetArn\":\"$DLQ_ARN\",\"maxReceiveCount\":\"3\"}"}
EOF
aws sqs set-queue-attributes --queue-url "$QURL" --attributes file://$REDRIVE --endpoint-url "$EP"
rm -f "$REDRIVE"
aws sqs get-queue-attributes --queue-url "$QURL" --attribute-names All --endpoint-url "$EP"
