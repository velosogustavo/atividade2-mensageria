import os

import boto3

ENDPOINT = os.environ.get("SQS_ENDPOINT", "http://localhost:9324")
REGIAO = os.environ.get("AWS_DEFAULT_REGION", "us-east-1")
NOME_FILA = os.environ.get("SQS_FILA", "guias")


def cliente():
    if ENDPOINT == "aws":
        return boto3.client("sqs", region_name=REGIAO)
    return boto3.client(
        "sqs", endpoint_url=ENDPOINT, region_name=REGIAO,
        aws_access_key_id="x", aws_secret_access_key="x")


sqs = cliente()
url = sqs.get_queue_url(QueueName=NOME_FILA)["QueueUrl"]
