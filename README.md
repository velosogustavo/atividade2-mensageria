# Atividade individual 2 · Mensageria

Infraestrutura de Software · ADS · CESAR School · 2026.2
Aluno(a): **Gustavo Rafael Renaux Veloso**

Um produtor publica pedidos de guia de transporte do Rota Vital numa fila compatível com o Amazon SQS, e consumidores retiram, processam e só então confirmam (apagam) cada mensagem.

**Caminho escolhido:** Caminho A, com ElasticMQ local em Docker (sem conta AWS e sem cartão).

- **Evidências:** pasta [`evidencias/`](evidencias/)

## Estrutura

| Arquivo | O que faz |
|---|---|
| `fila.py` | Cria o cliente boto3 e descobre a URL da fila `guias` (ElasticMQ por padrão; `SQS_ENDPOINT=aws` usa o SQS real) |
| `produtor.py` | Publica 20 pedidos válidos (`R-001` a `R-020`) e 1 inválido (sem `requisicaoId`) |
| `consumidor.py` | Long polling, processa, e só depois do sucesso chama `delete_message`. Em caso de erro **não** apaga e imprime o `ApproximateReceiveCount` |
| `scripts/criar_fila.sh` | Cria a fila `guias` com `VisibilityTimeout=15` |
| `scripts/limpar_fila.sh` | Esvazia a fila entre um experimento e outro |
| `scripts/criar_dlq.sh` | (Opcional) Cria `guias-dlq` e liga com `maxReceiveCount=3` |
| `scripts/ver_dlq.sh` | (Opcional) Mostra o que caiu na DLQ |

## Como rodar

Pré-requisitos: Docker, AWS CLI v2 e Python 3.12+ (no Windows, use o Git Bash ou o WSL).

```bash
pip install -r requirements.txt
```

**Terminal 1: subir o ElasticMQ (deixar rodando)**

```bash
docker run --rm -p 9324:9324 softwaremill/elasticmq-native
```

**Terminal 2: criar a fila com visibility timeout de 15 s**

```bash
bash scripts/criar_fila.sh
```

### Experimento 1: um consumidor

Num terminal:

```bash
python consumidor.py
```

Em outro terminal:

```bash
python produtor.py
```

Resultado esperado: as 20 guias `G-R-001` a `G-R-020` são geradas, e a mensagem inválida volta a cada ~15 s com `ApproximateReceiveCount` 1, 2, 3...

### Experimento 2: dois consumidores

Pare o consumidor (Ctrl+C) e esvazie a fila:

```bash
bash scripts/limpar_fila.sh
```

> O SQS só permite um purge por fila a cada 60 s. Se aparecer `PurgeQueueInProgress`, espere um minuto e rode de novo.

Abra dois terminais com `python consumidor.py` (cada um mostra o seu PID) e, num terceiro, rode `python produtor.py`.

### Experimento 3 (opcional): DLQ

```bash
bash scripts/limpar_fila.sh
bash scripts/criar_dlq.sh
python consumidor.py
python produtor.py
bash scripts/ver_dlq.sh
```

O `criar_dlq.sh` cria a `guias-dlq` com `maxReceiveCount=3`. Rode o consumidor e o produtor em terminais separados. Depois de ~45 s a inválida para de aparecer no consumidor, e o `ver_dlq.sh` mostra que ela foi para a DLQ.

### Caminho B (SQS real)

O mesmo código funciona no Amazon SQS. Configure as chaves com `aws configure` (nunca no código) e rode com `SQS_ENDPOINT=aws AWS_DEFAULT_REGION=<região> python consumidor.py`.

## Resultados observados

**Experimento 1 (um consumidor, PID 29684):** as 20 guias `G-R-001` a `G-R-020` foram geradas em ordem entre 13:02:16 e 13:02:17, cerca de 1 s depois do envio. A mensagem inválida falhou às 13:02:17, 13:02:32, 13:02:47 e 13:03:02 (de 15 em 15 s), com `ApproximateReceiveCount` 1, 2, 3 e 4. Ver [`03-um-consumidor.txt`](evidencias/03-um-consumidor.txt).

**Experimento 2 (dois consumidores):** o PID 20968 processou 9 guias (R-002, 004, 006, 008, 010, 013, 015, 017, 019) e o PID 24704 processou 11 (R-001, 003, 005, 007, 009, 011, 012, 014, 016, 018, 020), todas às 13:03:21–22. Cada guia foi processada uma única vez. A inválida passou pelos dois: falhou no PID 20968 às 13:03:22 (contagem 1) e 13:03:37 (2) e no PID 24704 às 13:03:52 (3). Ver [`04-dois-consumidores.txt`](evidencias/04-dois-consumidores.txt).

**Experimento 3 (DLQ, `maxReceiveCount=3`):** as 20 guias saíram às 13:04:22–23. A inválida falhou às 13:04:23, 13:04:38 e 13:04:53 (contagem 1, 2, 3) e depois não voltou mais para o consumidor. O `ver_dlq.sh` mostrou ela na `guias-dlq` com `ApproximateReceiveCount=4` e `DeadLetterQueueSourceArn` apontando para a fila `guias`. Ver [`05-dlq.txt`](evidencias/05-dlq.txt).

## Respostas

**1. Por que o consumidor só apaga a mensagem depois de processar? O que aconteceria se apagasse antes?**

Apagar a mensagem é como dizer à fila "pronto, terminei". Se o consumidor apagasse antes e depois desse erro ou caísse no meio do processamento, o pedido sumiria e a guia nunca seria gerada. Apagando só no final, se algo der errado a mensagem volta para a fila e alguém tenta de novo.

**2. Com dois consumidores, como as mensagens se dividiram? A ordem foi mantida? O que a documentação do SQS diz sobre ordem nas filas padrão?**

Elas foram divididas entre os dois: o PID 20968 pegou 9 guias e o PID 24704 pegou 11, sem repetir nenhuma. A ordem geral não foi mantida: os dois trabalharam ao mesmo tempo, então R-001 e R-002 foram para consumidores diferentes e saíram no mesmo segundo. A documentação do SQS diz que a fila padrão tenta manter a ordem ("best-effort ordering"), mas não garante. Para ordem garantida existe a fila FIFO.

**3. A fila padrão garante entrega pelo menos uma vez, e a mesma mensagem pode chegar duas vezes. O que isso exige do consumidor? Como vocês o tornariam idempotente?**

O consumidor precisa aguentar receber o mesmo pedido duas vezes sem gerar duas guias. Para isso, eu guardaria o `requisicaoId` de cada pedido já processado (numa tabela do banco com esse campo como chave única). Antes de gerar a guia, o consumidor confere se aquele ID já existe. Se existir, só apaga a mensagem e segue em frente.

**4. Expliquem o visibility timeout com o que viram na mensagem inválida. Para que serve uma DLQ?**

Quando um consumidor pega uma mensagem, ela fica "escondida" dos outros por um tempo, que aqui era de 15 s. Como a inválida dava erro e não era apagada, ela reaparecia a cada 15 s: no experimento 1 voltou às 13:02:17, 13:02:32, 13:02:47 e 13:03:02, com o contador subindo de 1 até 4. A DLQ serve para tirar da fila principal a mensagem que sempre falha: no experimento 3, depois de 3 tentativas (13:04:23, 13:04:38 e 13:04:53), ela foi para a `guias-dlq` e parou de atrapalhar, ficando guardada para alguém investigar.

**5. No Rota Vital, qual a diferença entre o hospital chamar a emissão de guia diretamente (síncrono) e passar por uma fila (assíncrono)? O que se ganha e o que se perde?**

No modo síncrono o hospital pede a guia e fica esperando a resposta. Se o serviço de guias estiver fora do ar ou lento, o hospital também trava. Com a fila, o hospital só deixa o pedido e segue a vida: nada se perde se o serviço cair, dá para colocar mais consumidores quando o movimento aumenta e os picos ficam esperando na fila. Em troca, perde-se a resposta imediata (a guia sai um pouco depois), a ordem não é garantida e o sistema fica mais complexo, porque é preciso tratar mensagens repetidas e falhas.

## Uso de IA

- **Ferramenta:** Claude (Anthropic).
- **Para que usei:** montar o código, rodar os testes e ajudar a escrever este README.
- **Como validei:** rodei os experimentos com o ElasticMQ e conferi as saídas salvas em [`evidencias/`](evidencias/).
