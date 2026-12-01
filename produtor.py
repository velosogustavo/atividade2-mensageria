import json

from fila import sqs, url

for i in range(1, 21):
    pedido = {"requisicaoId": f"R-{i:03d}", "hospital": "H-Recife"}
    sqs.send_message(QueueUrl=url, MessageBody=json.dumps(pedido))
    print("enviado", pedido)

sqs.send_message(QueueUrl=url, MessageBody=json.dumps({"hospital": "H-Recife"}))
print("enviado (INVALIDO)", {"hospital": "H-Recife"})
print("21 mensagens enviadas")
