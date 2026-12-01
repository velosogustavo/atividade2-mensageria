import json
import os
from datetime import datetime

from fila import sqs, url

PID = os.getpid()


def agora():
    return datetime.now().strftime("%H:%M:%S")


def processar(pedido):
    if "requisicaoId" not in pedido:
        raise ValueError("mensagem sem requisicaoId")
    print(f"[{agora()}] PID {PID} | guia G-{pedido['requisicaoId']} | {pedido.get('hospital')}")


print(f"[{agora()}] consumidor iniciado (PID {PID}) lendo {url}")
while True:
    resp = sqs.receive_message(
        QueueUrl=url, MaxNumberOfMessages=10, WaitTimeSeconds=10,
        MessageSystemAttributeNames=["ApproximateReceiveCount"])
    for m in resp.get("Messages", []):
        try:
            processar(json.loads(m["Body"]))
            sqs.delete_message(QueueUrl=url, ReceiptHandle=m["ReceiptHandle"])
        except Exception as e:
            tentativas = m.get("Attributes", {}).get("ApproximateReceiveCount")
            print(f"[{agora()}] PID {PID} | FALHOU; volta para a fila: {e} | "
                  f"ApproximateReceiveCount={tentativas} | corpo={m['Body']}")
