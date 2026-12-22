# 🐘 Liga Sudoers — Database Engineering

> 🗺️ **Na Jornada, este curso é «O banco que não pode cair».** O seu trabalho é transformar esse servidor solitário num cluster que sobrevive a erro humano, a queda de servidor e ao próprio crescimento.
> Veja onde ele fica no [Mapa da Jornada](https://sudoers-ai.github.io/#/mapa/database_engineer) e [como a Jornada funciona](https://sudoers-ai.github.io/#/como).

> Você só precisa de Docker: tudo roda em containers na sua máquina.

Bem-vindo ao **Database Engineering**. Este é um laboratório 100% prático:
você recebe o banco de produção da Liga Sudoers, com 18 meses de vendas,
rodando num único servidor, sem backup e sem réplica. Se o disco morrer hoje, a empresa acaba.

O seu trabalho é transformar esse servidor solitário num cluster que
sobrevive a erro humano, a queda de servidor e ao próprio crescimento.

---

## 🎯 O que você vai aprender

Não é "decorar `pg_dump`". É saber responder, com números, as duas perguntas
que todo DBE ouve um dia:

| Pergunta | Nome técnico | Exemplo |
|---|---|---|
| "Se der problema, **quanto dado** a gente perde?" | **RPO** (*Recovery Point Objective*) | "perdemos no máximo 1 minuto de vendas" |
| "Se der problema, **quanto tempo** a gente fica fora?" | **RTO** (*Recovery Time Objective*) | "voltamos em 30 segundos" |

Ao final você terá feito, com as próprias mãos:

* **backup lógico** (`pg_dump`, `pg_restore`) e restauração de uma tabela só;
* **backup físico** (`pg_basebackup`) e a restauração de um servidor inteiro;
* **arquivamento de WAL** e **restauração point-in-time (PITR)**: voltar o
  banco para o segundo antes de um `UPDATE` desastroso;
* **replicação física assíncrona** com duas réplicas e *replication slots*;
* **replicação síncrona** (`FIRST`, `ANY`, `remote_apply`) e o preço dela;
* **failover**, **split-brain**, **timelines**, `pg_rewind` e **switchover**;
* **replicação lógica** para um PostgreSQL de versão mais nova (17 → 18);
* **particionamento** de uma tabela de 150 mil pedidos, sem perder venda.

---

## 📨 As perguntas da diretoria

A Liga Sudoers cresceu. O CTO trouxe para você a lista que tira o sono dele.
Cada pergunta vira uma etapa da trilha:

| # | A pergunta | Onde você responde |
|---|---|---|
| 1 | "Alguém apagou uma tabela. A gente consegue voltar?" | [2. Backup lógico](./etapas/02_backup_logico/README.md) |
| 2 | "O disco do servidor morreu. A gente volta **inteiro**?" | [3. Backup físico](./etapas/03_backup_fisico/README.md) |
| 3 | "Um `UPDATE` errado rodou às 14h03. Dá para voltar às 14h02?" | [4. PITR](./etapas/04_pitr/README.md) |
| 4 | "O servidor caiu. Quanto tempo ficamos fora?" | [5. Réplicas](./etapas/05_replicacao_assincrona/README.md) e [7. Failover](./etapas/07_failover/README.md) |
| 5 | "Podemos perder uma venda que o cliente viu confirmada?" | [6. Replicação síncrona](./etapas/06_replicacao_sincrona/README.md) |
| 6 | "Dá para migrar para o PostgreSQL 18 sem parar a loja?" | [8. Replicação lógica](./etapas/08_replicacao_logica/README.md) |
| 7 | "A tabela de pedidos não para de crescer. E agora?" | [9. Particionamento](./etapas/09_particionamento/README.md) |

---

## 🏗️ O cluster que você vai operar

Cinco servidores PostgreSQL, cada um num container, todos na mesma rede:

```
                         ┌──────────────────────────┐
     make carga ───────► │  primario   (PG 17)      │  produção: 100 mil pedidos
     (vendas)            │  localhost:5460          │
                         └────────────┬─────────────┘
                     WAL (etapa 5)    │       replicação lógica (etapa 8)
               ┌──────────────────────┼─────────────────────────┐
               ▼                      ▼                         ▼
   ┌───────────────────┐  ┌───────────────────┐   ┌───────────────────────┐
   │ replica1  (PG 17) │  │ replica2  (PG 17) │   │  logico    (PG 18)    │
   │ nasce VAZIA       │  │ nasce VAZIA       │   │  versão nova, vazio   │
   └───────────────────┘  └───────────────────┘   └───────────────────────┘

   ┌───────────────────┐       ┌────────────────────────────────────────┐
   │ restauracao (17)  │ ◄──── │  /backup  (volume compartilhado)       │
   │ nasce VAZIO       │       │  dumps, backups físicos, arquivo de WAL│
   └───────────────────┘       └────────────────────────────────────────┘
```

* O **`primario`** é o único que já nasce com dados.
* **`replica1`**, **`replica2`** e **`restauracao`** nascem **vazios**: o
  container fica no ar, mas sem PostgreSQL, esperando você colocar dados na
  pasta deles. É você quem transforma cada um em réplica ou em servidor
  restaurado.
* O **`logico`** é um PostgreSQL 18 recém-instalado, com o banco vazio.
* Todos enxergam a pasta **`/backup`**: é o "storage de backup" da empresa.

---

## ✅ Pré-requisitos

* [ ] **Docker** e **Docker Compose v2** (o comando é `docker compose`, com espaço)
* [ ] **`make`** — todos os comandos da trilha começam com ele
* [ ] ~2 GB de RAM livres e ~2 GB de disco para as imagens

> **Você não precisa instalar PostgreSQL nem cliente nenhum.** Tudo roda
> dentro de containers.

Escolha o guia do seu sistema. Cada um instala o Docker, o `make` e o `git`
do zero, passo a passo, e baixa o repositório no lugar certo. Você faz uma
vez só:

| Sistema | Guia | Tempo |
|---|---|---|
| 🪟 Windows 10 ou 11 | **[Preparando o Windows](./docs/windows.md)** (WSL2 + Docker Desktop) | ~20 min |
| 🍎 Mac (Apple Silicon ou Intel) | **[Preparando o Mac](./docs/mac.md)** (Docker Desktop) | ~15 min |
| 🐧 Linux (Ubuntu, Debian, Fedora) | **[Preparando o Linux](./docs/linux.md)** (Docker Engine) | ~10 min |

Ao terminar o guia, volte para cá e continue do passo
[3. Confira o terreno](#3-confira-o-terreno).

### 🪟 Estou no Windows

> ⚠️ No Windows, **todos os comandos da trilha são digitados no terminal do
> Ubuntu (WSL)**, nunca no PowerShell. O [guia](./docs/windows.md) explica
> por quê.

### 🍎🐧 Já tenho o Docker

Se o `docker compose version` (com espaço) já responde com um número de
versão, falta só o `make`, que não vem com o Docker:

| Sistema | Como instalar |
|---|---|
| Ubuntu / Debian | `sudo apt update && sudo apt install make` |
| Fedora | `sudo dnf install make` |
| Mac | `xcode-select --install` |

Se você tem um PostgreSQL instalado na máquina, ele **não atrapalha**: as
portas deste repositório (5460 a 5464) são outras.

---

## ▶️ Começando em 5 minutos

### 1. Baixe o repositório

Digite uma linha de cada vez:

```bash
mkdir -p ~/jornada
cd ~/jornada
git clone https://github.com/sudoers-ai/database_engineer.git
cd database_engineer
```

É a mesma pasta do botão **Instalar**, então a Jornada reconhece a cópia. Se ela já estiver aberta, recarregue a página.

Já baixou em outra pasta e ainda não clicou em **Instalar**? No terminal, crie a pasta com `mkdir -p ~/jornada`, mova o curso com `mv ~/database_engineer ~/jornada/` (se você baixou em outro lugar, troque `~/database_engineer` por ele) e recarregue a página. Se já clicou, peça ajuda na Recepção da Liga antes de mover.

(Se você seguiu um dos guias de preparação, [Windows](./docs/windows.md),
[Mac](./docs/mac.md) ou [Linux](./docs/linux.md), já fez isso. No Windows,
dentro do terminal do Ubuntu.)

### 2. Confira se você tem o `make`

<!-- rodar: shell -->
```bash
make --version
```

Tem que aparecer a versão, em algo como:

```text
GNU Make 4.3
```

Se aparecer `make: command not found` (ou `comando não encontrado`):

* **no Windows**, você provavelmente está no PowerShell. Abra o terminal do
  **Ubuntu** e veja o [guia de preparação](./docs/windows.md);
* **no Linux ou no Mac**, instale com o comando da tabela
  [logo acima](#-já-tenho-o-docker) e repita este passo.

### 3. Confira o terreno

<!-- rodar: shell -->
```bash
make verificar
```

Ele checa Docker, Compose, portas e memória, e diz em português o que fazer se
algo estiver errado. Saída esperada:

```
Conferindo o ambiente

  ✅ Docker respondendo (29.9.0)
  ✅ Docker Compose v2 (5.6.0)
  ✅ porta 5460 livre (primario)
  ✅ porta 5461 livre (replica1)
  ✅ porta 5462 livre (replica2)
  ✅ porta 5463 livre (restauracao)
  ✅ porta 5464 livre (logico)
  ✅ memória disponível para o Docker: 31 GB

Tudo certo. Próximo passo: make subir
```

> Se alguma porta estiver ocupada, a mensagem diz qual linha do arquivo `.env`
> trocar. Não precisa mexer em mais nada.

### 4. Suba o cluster

<!-- rodar: shell -->
```bash
make subir
```

Na primeira vez ele baixa as imagens do PostgreSQL 17 e 18 (uns 900 MB) e
gera os 18 meses de pedidos. No fim:

```
...
  Tudo no ar.
  Primeira vez? Continue em etapas/01_primario/README.md
  Voltando?     make status mostra onde voce parou
```

### 5. Confira que subiu

<!-- rodar: shell -->
```bash
make status
```

```
NÓ           SITUAÇÃO               PAPEL        TL  LSN          LÊ DE      RÉPLICAS PG
primario     no ar                  primário     1   0/6FF15B8    -          0        17
replica1     esperando dados
replica2     esperando dados
restauracao  esperando dados
logico       no ar                  primário     1   0/1BC72B8    -          0        18

A TRILHA   ✅ feito   ⬜ falta
  1 primário         ⬜ experimento do WAL   ⬜ queda de energia   ⬜ um dia de vendas
  2 backup lógico    ⬜ dumps (3 formatos)   ⬜ usuários   ⬜ tabela restaurada   ⬜ cópia removida
  3 backup físico    ⬜ backup físico   ⬜ backup compactado   ⬜ restauração em outro nó
  4 PITR             ⬜ arquivamento do WAL   ⬜ backup base   ⬜ volta no tempo   ⬜ produção consertada
  5 réplicas         ⬜ replicador   ⬜ replica1   ⬜ replica2   ⬜ slots   ⬜ teste de fogo   ⬜ réplica não é backup
  6 síncrona         ⬜ testes síncronos   ⬜ linhas nas réplicas   ⬜ de volta ao assíncrono
  7 failover         ⬜ primario de volta   ⬜ cluster refeito   ⬜ 3 fases   ⬜ sem split-brain
  8 lógica           ⬜ wal_level logical   ⬜ dados no logico   ⬜ DDL   ⬜ sequências   ⬜ ensaio desmontado
  9 particionamento  ⬜ pedidos particionada   ⬜ chave e índice   ⬜ partição arquivada   ⬜ legado removido   ⬜ réplicas

  ➡️  Continue na etapa 1 - Conhecer o primário: etapas/01_primario/README.md
     O que falta nela, item por item: make conferir e=1
```

A saída tem duas partes:

* **A tabela de cima é o retrato do cluster**, e você vai olhar para ela o
  tempo todo. Por enquanto, só o `primario` e o `logico` têm PostgreSQL
  rodando. Os outros três estão **esperando dados**: é assim mesmo. As
  colunas `TL` (timeline) e `LSN` (posição no WAL) vão fazer sentido na
  etapa 1.
* **A TRILHA** mostra, etapa por etapa, o que você já fez (✅) e o que falta
  (⬜). Agora está tudo em ⬜: você ainda não começou. A linha com ➡️ diz qual
  é a próxima etapa e qual roteiro abrir.

Guarde este comando: é com ele que você começa toda aula.

### 6. Confira a etapa

Toda etapa da trilha termina do mesmo jeito: com `make conferir e=N`, em que
`N` é o número da etapa. Ele confere, item por item, se a etapa está
completa. A preparação do ambiente é a etapa 0:

<!-- rodar: shell -->
```bash
make conferir e=0
```

```
Conferindo a etapa 0 - Ambiente

  ✅ os 5 containers estão criados e ligados: primario replica1 replica2 restauracao logico
  ✅ primario (PostgreSQL 17) aceita conexões, com a loja carregada: 500 pessoas, 200 produtos, 100000 pedidos
  ✅ logico (PostgreSQL 18) aceita conexões
  ✅ replica1 esperando dados, replica2 esperando dados, restauracao esperando dados
       "esperando dados" não é erro: esses nós nascem vazios e você os enche nas etapas 3, 4 e 5.
  ✅ storage de backup montado em /backup

✅ Etapa 0 conferida. Roteiro seguinte: etapas/01_primario/README.md
```

Cinco ✅ e a frase **Etapa 0 conferida**: o cluster está pronto. Se aparecer
um ❌, o texto entre parênteses diz o que fazer.

---

## 🚪 O que subiu

| Nó | Container | Endereço | Para que serve |
|---|---|---|---|
| `primario` | `dbe_primario` | `localhost:5460` | produção (PG 17) |
| `replica1` | `dbe_replica1` | `localhost:5461` | vira réplica na etapa 5 |
| `replica2` | `dbe_replica2` | `localhost:5462` | vira réplica na etapa 5 |
| `restauracao` | `dbe_restauracao` | `localhost:5463` | recebe os backups (etapas 3 e 4) |
| `logico` | `dbe_logico` | `localhost:5464` | PG 18, recebe a replicação lógica (etapa 8) |

Em todos: banco `liga_sudoers`, usuário `sudoers`, senha `password`.

Você não precisa de cliente instalado. Duas formas de entrar num nó:

```bash
make psql n=primario     # abre o psql (o "prompt do banco")   - saia com \q
make bash n=primario     # abre um terminal DENTRO do servidor - saia com exit
```

Troque `primario` pelo nó que quiser. O `make bash` é o equivalente a entrar
por SSH no servidor: é lá que rodam `pg_dump`, `pg_basebackup` e companhia.

---

## 📖 Como ler os roteiros

Todo bloco de comando dos roteiros diz **onde** ele deve ser colado:

| Aviso antes do bloco | Onde colar |
|---|---|
| 🖥️ **No seu terminal** | no terminal da sua máquina, na pasta do repositório |
| 🐘 **No psql do `replica1`** | dentro do `make psql n=replica1` |
| 📦 **No terminal do `primario`** | dentro do `make bash n=primario` |
| 🔌 **No terminal do `primario` desligado** | dentro do `make bash-desligado n=primario` (etapa 7) |

> **Dica:** deixe três janelas abertas: uma no seu terminal, uma no psql do
> `primario` e uma livre para os outros nós. Errar de janela é o erro número
> 1 desta disciplina — e, num servidor de verdade, o mais perigoso.

> **Sobre o `make status` nos roteiros:** eles pedem esse comando o tempo
> todo, para você olhar o cluster. A saída escrita no roteiro mostra só o
> retrato (a tabela de cima), que é o que interessa naquele ponto. No seu
> terminal, logo abaixo dele, vem sempre **A TRILHA**: pode ignorar, ou usar
> para se localizar.

---

## 🗺️ A trilha

Cada etapa é uma pasta com o seu próprio README. **Siga na ordem** — cada uma
termina dizendo para onde ir.

| # | Etapa | O que você faz | A prova de que deu certo | Vale |
|---|---|---|---|---|
| 0 | [Ambiente](#4-suba-o-cluster) | Sobe o cluster | `make conferir e=0` | base (não conta) |
| 1 | [Conhecer o primário](./etapas/01_primario/README.md) | Explora o servidor, os arquivos e o WAL | `make conferir e=1`, e você sabe dizer o RPO e o RTO de hoje | conta |
| 2 | [Backup lógico](./etapas/02_backup_logico/README.md) | `pg_dump` em 3 formatos e restaura uma tabela apagada | `make conferir e=2` | conta |
| 3 | [Backup físico](./etapas/03_backup_fisico/README.md) | `pg_basebackup` e restaura o servidor inteiro em outro nó | `make conferir e=3` | conta |
| 4 | [PITR](./etapas/04_pitr/README.md) | Arquiva o WAL e volta ao segundo antes de um desastre | `make conferir e=4` | conta |
| 5 | [Replicação assíncrona](./etapas/05_replicacao_assincrona/README.md) | Cria duas réplicas com *replication slots* | `make conferir e=5` | conta |
| 6 | [Replicação síncrona](./etapas/06_replicacao_sincrona/README.md) | Garante que nenhuma venda confirmada se perca | `make conferir e=6` | conta |
| 7 | [Failover e switchover](./etapas/07_failover/README.md) | Derruba o primário, promove a réplica e reconstrói o cluster | `make conferir e=7` | conta |
| 8 | [Replicação lógica](./etapas/08_replicacao_logica/README.md) | Replica para o PostgreSQL 18 e ensaia a migração | `make conferir e=8` | conta |
| 9 | [Particionamento](./etapas/09_particionamento/README.md) | Particiona `pedidos` por mês, sem parar a loja | `make conferir e=9` | conta |
| 10 | [Desafios](./desafios/desafios.md) | Júnior, Pleno e Sênior, sem roteiro | Os seus entregáveis | extra (não conta) |

Tempo estimado: 6 a 8 horas, que podem ser divididas em várias aulas. O
ambiente guarda o seu progresso entre uma aula e outra (`make derruba` no
fim da aula, `make subir` no começo da próxima).

> **Faltou numa aula?** As etapas 2, 3, 4 e 9 dependem só do `primario`.
> As etapas 6, 7 e 8 usam o que a etapa 5 cria (as duas réplicas e o usuário
> `replicador`): se você não a fez, faça a [etapa 5](./etapas/05_replicacao_assincrona/README.md)
> antes delas. O `make status` avisa quando for o caso.

Toda etapa termina com o mesmo comando, `make conferir e=N` (o `N` é o número
da etapa na tabela acima), e `make status` mostra a qualquer momento onde
você está. Os dois estão explicados logo abaixo.

---

## 🧭 Onde eu parei? Fiz certo?

Dois comandos acompanham você pela trilha inteira. Eles olham o **estado** do
cluster (os arquivos de backup, as tabelas, quem replica de quem), e não o
que você digitou. E só **leem**: nada é alterado, então pode rodar quantas
vezes quiser.

```bash
make status          # o retrato do cluster e onde eu parei (o resumo de cada etapa)
make conferir e=4    # fiz certo? uma etapa (aqui, a 4), item por item
```

### `make status` — onde eu parei?

É o comando do começo de cada aula. Este é o de quem terminou a etapa 4:

```
NÓ           SITUAÇÃO               PAPEL        TL  LSN          LÊ DE      RÉPLICAS PG
primario     no ar                  primário     1   0/110346E8   -          0        17
replica1     esperando dados
replica2     esperando dados
restauracao  no ar                  primário     2   0/100C9AB8   -          0        17
logico       no ar                  primário     1   0/1C16088    -          0        18

A TRILHA   ✅ feito   ⬜ falta
  1 primário         ✅ experimento do WAL   ✅ queda de energia   ✅ um dia de vendas
  2 backup lógico    ✅ dumps (3 formatos)   ✅ usuários   ✅ tabela restaurada   ✅ cópia removida
  3 backup físico    ✅ backup físico   ✅ backup compactado   ✅ restauração em outro nó
  4 PITR             ✅ arquivamento do WAL   ✅ backup base   ✅ volta no tempo   ✅ produção consertada
  5 réplicas         ⬜ replicador   ⬜ replica1   ⬜ replica2   ⬜ slots   ⬜ teste de fogo   ⬜ réplica não é backup
  6 síncrona         ⬜ testes síncronos   ⬜ linhas nas réplicas   ⬜ de volta ao assíncrono
  7 failover         ⬜ primario de volta   ⬜ cluster refeito   ⬜ 3 fases   ⬜ sem split-brain
  8 lógica           ⬜ wal_level logical   ⬜ dados no logico   ⬜ DDL   ⬜ sequências   ⬜ ensaio desmontado
  9 particionamento  ⬜ pedidos particionada   ⬜ chave e índice   ⬜ partição arquivada   ⬜ legado removido   ⬜ réplicas

  ➡️  Continue na etapa 5 - Replicação assíncrona: etapas/05_replicacao_assincrona/README.md
     O que falta nela, item por item: make conferir e=5
```

Em cima, o retrato do cluster. Embaixo, **A TRILHA**: ✅ é o que já está
feito, ⬜ o que falta, e a linha com ➡️ diz qual roteiro abrir. Três coisas
que você pode ver nela:

* **"Você está no meio da etapa N"** — a etapa foi começada e não terminada.
  `make conferir e=N` mostra o que falta;
* **"não deu para olhar: nó desligado"** — a conferência daquela etapa
  precisa de um nó que está desligado no retrato. Ligue com
  `make ligar n=<nó>` (no meio da etapa 7, nó desligado faz parte do
  roteiro);
* **uma etapa antiga perder o ✅ por um tempo** — acontece no meio da etapa
  7, em que o `primario` cai de propósito: as etapas 5 e 6 voltam a ficar
  verdes quando você devolve o posto a ele, no fim do roteiro.

### `make conferir e=N` — fiz certo?

É o comando do **fim** de cada etapa (o roteiro lembra você). Ele mostra um
item por linha:

| Símbolo | Quer dizer | O que fazer |
|---|---|---|
| ✅ | Está feito e está certo | Nada |
| ❌ | Falta fazer, ou ficou diferente do esperado | O texto entre parênteses diz qual seção do roteiro resolve. Refaça aquele trecho e confira de novo |
| ⚠️ | Um lembrete | Leia; não impede de seguir |

Por exemplo, quem chega à etapa 5 e ainda não criou as réplicas vê:

```
Conferindo a etapa 5 - Replicação assíncrona

  ❌ falta o usuário replicador com REPLICATION (seção 5.1)
  ❌ falta a linha do replicador no pg_hba.conf (seção 5.1)
  ❌ o nó replica1 ainda está vazio, esperando dados (seções 5.2 e 5.4)
  ❌ o nó replica2 ainda está vazio, esperando dados (seções 5.2 e 5.4)
  ❌ os slots replica1 e replica2 deveriam existir e estar ativos no primario
  ❌ a tabela teste_replicacao não existe (seção 5.3)
  ❌ a tabela teste_wal ainda existe: falta o DROP da seção 5.7 (réplica não é backup)

   Dúvidas comuns: docs/faq.md

❌ Etapa 5: 7 pendência(s). Cada ❌ diz, entre parênteses, o que resolve. Roteiro: etapas/05_replicacao_assincrona/README.md

make: *** [Makefile:110: conferir] Error 1
```

Cada ❌ diz o que falta e, entre parênteses, em que seção do roteiro está a
solução (`seção 5.1`, `seções 5.2 e 5.4`...).

> A última linha, `make: *** [...] Error 1`, aparece sempre que há um ❌. Não é
> um erro novo: é só o `make` avisando que a conferência não passou.

O que cada conferência olha:

| Comando | Roteiro | O que é conferido |
|---|---|---|
| `make conferir e=0` | este README | os 5 containers ligados, o `primario` com a loja carregada, o `logico` respondendo |
| `make conferir e=1` | [Conhecer o primário](./etapas/01_primario/README.md) | a tabela do experimento do WAL, a linha que sobreviveu à queda, as vendas simuladas |
| `make conferir e=2` | [Backup lógico](./etapas/02_backup_logico/README.md) | os dumps nos 3 formatos, os usuários, a tabela restaurada inteira |
| `make conferir e=3` | [Backup físico](./etapas/03_backup_fisico/README.md) | o backup físico e o compactado, e o nó `restauracao` no ar a partir dele |
| `make conferir e=4` | [PITR](./etapas/04_pitr/README.md) | o arquivamento do WAL, o backup base, a volta no tempo e a produção consertada |
| `make conferir e=5` | [Replicação assíncrona](./etapas/05_replicacao_assincrona/README.md) | o usuário replicador, as duas réplicas recebendo WAL, os slots |
| `make conferir e=6` | [Replicação síncrona](./etapas/06_replicacao_sincrona/README.md) | as linhas de todos os testes e o cluster de volta ao assíncrono |
| `make conferir e=7` | [Failover e switchover](./etapas/07_failover/README.md) | o `primario` de volta ao posto numa timeline nova, o cluster reconstruído, nenhum split-brain |
| `make conferir e=8` | [Replicação lógica](./etapas/08_replicacao_logica/README.md) | os dados no PostgreSQL 18, o DDL nos dois lados, as sequências, o ensaio desmontado |
| `make conferir e=9` | [Particionamento](./etapas/09_particionamento/README.md) | `pedidos` particionada, a partição antiga arquivada, as réplicas em dia |

Duas etapas deixam de ter rastro mais adiante, de propósito: a seção 5.7
apaga a tabela do experimento da etapa 1, e a etapa 4 reaproveita o nó que a
etapa 3 restaurou. Nos dois casos a conferência avisa que aquele trecho
"ficou para trás" e segue marcando a etapa como feita.

### Voltando para a aula seguinte

1. Na pasta do repositório, suba o cluster: `make subir`. Os seus dados
   continuam onde você deixou.
2. Rode `make status` e leia a linha com ➡️.
3. Abra o roteiro que ela indica e continue de onde parou. Na dúvida sobre o
   que já fez dentro da etapa, `make conferir e=N` mostra item por item.
4. Ao terminar a etapa, rode o `make conferir e=N` dela.
5. Ao fim da aula, `make derruba` para os containers e **mantém** o seu
   progresso.

---

## 🚨 Os chamados do dia a dia

Terminou o passo a passo? Agora o trabalho chega como chega na vida real: alguém
relata um problema, sem dizer a causa. O chamado cria o problema no **seu**
cluster; você investiga, conserta e a conferência diz se ficou certo **sem
estragar o resto**.

```bash
make cenario c=j1     # abre o chamado j1: cria o problema e mostra o pedido
make dica c=j1        # a próxima dica (são 3 por chamado)
make conferir c=j1    # resolveu?
make cenarios         # os 9 chamados: abertos, resolvidos e as dicas vistas
make cenario c=0      # desfaz o chamado aberto (os seus arquivos ficam)
```

| Nível | Chamado | Quem pede | O pedido | Vem depois da etapa |
|---|---|---|---|---|
| 🟢 Júnior | [j1](./cenarios/j1/chamado.md) | Bruno, de Produto | O reajuste de preços não termina | 1 |
| 🟢 Júnior | [j2](./cenarios/j2/chamado.md) | Marina, de Marketing | Sumiram cupons da campanha | 2 |
| 🟢 Júnior | [j3](./cenarios/j3/chamado.md) | Mariana, de Plataforma | O disco do banco só cresce | 5 |
| 🟡 Pleno | [p1](./cenarios/p1/chamado.md) | Diego, de Engenharia de Dados | O alerta do arquivamento não para | 4 |
| 🟡 Pleno | [p2](./cenarios/p2/chamado.md) | Carla, de Atendimento | As vendas não confirmam | 5 e 6 |
| 🟡 Pleno | [p3](./cenarios/p3/chamado.md) | Bianca, de Dados & BI | O painel do BI parou no tempo | 8 |
| 🔴 Sênior | [s1](./cenarios/s1/chamado.md) | Rafaela, da Controladoria | As mensalidades viraram R$ 9,90 | 4 |
| 🔴 Sênior | [s2](./cenarios/s2/chamado.md) | Teresa, da Diretoria de Operações | Duas lojas vendendo em servidores diferentes | 5 e 7 |
| 🔴 Sênior | [s3](./cenarios/s3/chamado.md) | Gabriela, de Governança | Os eventos não têm retenção nem partição para o mês que vem | 9 |

* **Um chamado aberto de cada vez.** Os problemas mexem no mesmo cluster.
* Enquanto um chamado está aberto, o `make status` pode mostrar pendência numa
  etapa antiga (é o próprio problema). `make cenario c=0` devolve o cluster.
* Alguns chamados param, religam ou promovem nós do **seu** laboratório. Nada
  fora dele é tocado.

---

## 📺 Recursos complementares

Os vídeos abaixo, do canal da Sudoers, explicam os fundamentos que esta
disciplina coloca em prática. Assista antes da etapa indicada.

- [Aula 03 - A importância do ACID](https://www.youtube.com/watch?v=3GlHqI0LP9w&list=PLD3-a_5KsN3kBwoeBT78q1ZyARwtwhjwT&index=14) — o "D" de durabilidade é o assunto inteiro deste repositório (antes da etapa 1)  
- [Aula 16 - A importância da Durabilidade](https://www.youtube.com/watch?v=SbPvboEf5lE&list=PLD3-a_5KsN3kBwoeBT78q1ZyARwtwhjwT&index=37) — por que o banco escreve no WAL antes de escrever na tabela (antes da etapa 1)  
- [Aula 17 - Durabilidade: mão na massa](https://www.youtube.com/watch?v=RJDlf1eJiKk&list=PLD3-a_5KsN3kBwoeBT78q1ZyARwtwhjwT&index=38) — o mesmo assunto, no terminal (antes da etapa 4)  
- [Aula 02 - Transacional](https://www.youtube.com/watch?v=e5jm15ui1T0&list=PLD3-a_5KsN3kBwoeBT78q1ZyARwtwhjwT&index=13) — o tipo de banco que você vai operar  
- [Aula 04 - Limitação do Transacional](https://www.youtube.com/watch?v=0jdFniqu-pE&list=PLD3-a_5KsN3kBwoeBT78q1ZyARwtwhjwT&index=15) — por que a tabela que cresce sem parar vira problema (antes da etapa 9)  
- [Curso de SQL Básico](https://www.youtube.com/watch?v=aQd5_vcn18U&list=PLD3-a_5KsN3nuXukrq8kCYtxnZR4FD2nJ) — se o `SELECT`, o `INSERT` e o `UPDATE` ainda não são naturais para você, comece por aqui  

**Por etapa**, dos cursos [PostgreSQL Administração](https://www.youtube.com/playlist?list=PLD3-a_5KsN3keC87CbcW8qSiWlFy7G7bA),
[PostgreSQL Backup/Restore](https://www.youtube.com/playlist?list=PLD3-a_5KsN3mhIuEYsg6mgViiEUzxlfgb) e
[PostgreSQL Replicação](https://www.youtube.com/playlist?list=PLD3-a_5KsN3kWXVhnSjF4h8eCRYMObzwL):

> ⚠️ **Assista pelo conceito e siga os comandos do roteiro.** Os cursos de
> PostgreSQL foram gravados entre 2020 e 2022, em máquinas virtuais e numa versão
> mais antiga do banco. Três diferenças que você vai notar:
>
> * o vídeo fala em *master* e *slave*; aqui, **primário** e **réplica**;
> * os de restauração falam em `recovery.done`, do tempo do `recovery.conf`. Desde
>   a versão 12 esse arquivo não existe: usa-se o `recovery.signal`;
> * os caminhos e o `pg_ctlcluster` são do Ubuntu; aqui tudo roda em containers.

*Etapa 1 — Conhecer o primário*
- [Administração 07 - Arquivos e diretórios](https://www.youtube.com/watch?v=poWgX1tXcsM&list=PLD3-a_5KsN3keC87CbcW8qSiWlFy7G7bA) (8 min) — onde o dado mora (seção 1.2)  
- [Administração 18 - Reload](https://www.youtube.com/watch?v=mlnPRZO2Eww&list=PLD3-a_5KsN3keC87CbcW8qSiWlFy7G7bA) (8 min) — mudar configuração sem parar o banco (seção 1.3)  
- [Administração 20 - Parada Fast](https://www.youtube.com/watch?v=riiSGQLoVpI&list=PLD3-a_5KsN3keC87CbcW8qSiWlFy7G7bA) (3 min) — desligar do jeito limpo  
- [Administração 21 - Parada Immediate](https://www.youtube.com/watch?v=HNRBtl0ERU0&list=PLD3-a_5KsN3keC87CbcW8qSiWlFy7G7bA) (4 min) — e do jeito que obriga o WAL a trabalhar (seção 1.5)  

*Etapa 2 — Backup lógico*
- [Backup/Restore 01 - Backup de Databases](https://www.youtube.com/watch?v=aCvAFbOzfLY&list=PLD3-a_5KsN3mhIuEYsg6mgViiEUzxlfgb) (11 min) — o dump  
- [Backup/Restore 03 - Restauração de Databases](https://www.youtube.com/watch?v=g5kaWHK_bGg&list=PLD3-a_5KsN3mhIuEYsg6mgViiEUzxlfgb) (4 min) — a volta  
- [Backup/Restore 05 - Restauração com pg_restore](https://www.youtube.com/watch?v=6r1nzXiFN7I&list=PLD3-a_5KsN3mhIuEYsg6mgViiEUzxlfgb) (4 min) — para trazer só uma tabela (seção 2.6)  

*Etapa 3 — Backup físico*
- [Backup/Restore 08 - Copiando o Cluster](https://www.youtube.com/watch?v=qojUzObTgRc&list=PLD3-a_5KsN3mhIuEYsg6mgViiEUzxlfgb) (9 min) — a cópia do cluster inteiro  
- [Backup/Restore 11 - Testando um Backup](https://www.youtube.com/watch?v=OWI3H_FAoJg&list=PLD3-a_5KsN3mhIuEYsg6mgViiEUzxlfgb) (3 min) — para a seção 3.4  

*Etapa 4 — PITR*
- [Backup/Restore 07 - Preparação Backup PITR](https://www.youtube.com/watch?v=hXJ6WFIgvkY&list=PLD3-a_5KsN3mhIuEYsg6mgViiEUzxlfgb) (9 min) — ligando o arquivamento (seção 4.2)  
- [Backup/Restore 09 - Restaurando o Cluster (parte 1)](https://www.youtube.com/watch?v=O5knybvQKss&list=PLD3-a_5KsN3mhIuEYsg6mgViiEUzxlfgb) (11 min) — a restauração (seção 4.7)  
- [Backup/Restore 09 - Restaurando o Cluster (parte 2)](https://www.youtube.com/watch?v=nQej5GD2u_0&list=PLD3-a_5KsN3mhIuEYsg6mgViiEUzxlfgb) (11 min) — continuação  

*Etapa 5 — Replicação assíncrona*
- [Replicação 01 - Preparando Master](https://www.youtube.com/watch?v=JnyguFPPQM0&list=PLD3-a_5KsN3kWXVhnSjF4h8eCRYMObzwL) (3 min) — o primário autoriza (seção 5.1)  
- [Replicação 02 - Preparando Slave](https://www.youtube.com/watch?v=bj20ET7izEQ&list=PLD3-a_5KsN3kWXVhnSjF4h8eCRYMObzwL) (4 min) — a réplica nasce (seção 5.2)  
- [Replicação 04 - Streaming Replication](https://www.youtube.com/watch?v=fohlg-LVLas&list=PLD3-a_5KsN3kWXVhnSjF4h8eCRYMObzwL) (3 min) — como o WAL chega lá  
- [Replicação 07 - Catálogo pg_stat_replication](https://www.youtube.com/watch?v=1jf5DgiL9A8&list=PLD3-a_5KsN3kWXVhnSjF4h8eCRYMObzwL) (4 min) — olhando dos dois lados (seção 5.3)  

*Etapa 6 — Replicação síncrona*
- [Replicação 06 - Réplica Síncrona](https://www.youtube.com/watch?v=0fg6fyX8BNs&list=PLD3-a_5KsN3kWXVhnSjF4h8eCRYMObzwL) (4 min) — o `COMMIT` que espera  

*Etapa 7 — Failover e switchover*
- [Replicação 08 - Promote](https://www.youtube.com/watch?v=AZEWcfLz0j8&list=PLD3-a_5KsN3kWXVhnSjF4h8eCRYMObzwL) (4 min) — promovendo a réplica (seção 7.3)  
- [Replicação 11 - Usando o pg_rewind](https://www.youtube.com/watch?v=d0LBfmaY3Jo&list=PLD3-a_5KsN3kWXVhnSjF4h8eCRYMObzwL) (10 min) — reconstruindo o antigo primário (seção 7.6)  
- [Replicação 12 - Fazendo o Failback](https://www.youtube.com/watch?v=O0IeswOF5Jg&list=PLD3-a_5KsN3kWXVhnSjF4h8eCRYMObzwL) (5 min) — devolvendo o posto (seção 7.7)  
- [Replicação 22 - Simulando Failover](https://www.youtube.com/watch?v=bSazDsEtwS4&list=PLD3-a_5KsN3kWXVhnSjF4h8eCRYMObzwL) (4 min) — com o repmgr, uma das ferramentas que automatizam isso (seção 7.9)  

Desses três cursos antigos, ainda não há vídeos para as etapas 8 (replicação lógica) e 9 (particionamento); a etapa 9 aparece na Jornada DBRE logo abaixo.

### 🎓 A Jornada DBRE — o curso completo

O curso **DBRE com PostgreSQL** (65 aulas, gravadas em 2026) é a Jornada DBRE
inteira. As aulas abaixo são as que este cluster coloca em prática, na etapa
que cada uma ensina. A [playlist completa](https://www.youtube.com/playlist?list=PLJduK3kNxbUY)
está no canal; as aulas de modelagem e transações estão na disciplina do Banco Sudoers.

*Etapa 1 — Conhecer o primário*
- [Aula 23 – Durabilidade, WAL e streaming: ler o log para fazer CDC](https://www.youtube.com/watch?v=lddXcbE1zPs&list=PLJduK3kNxbUY) — durabilidade e WAL, o assunto que abre a disciplina  

*Etapa 3 — Backup físico*
- [Curso de PostgreSQL Backup/Restore 02 - Backup de Cluster](https://www.youtube.com/watch?v=Om-15zGDuzA&list=PLJduK3kNxbUY) — a cópia do cluster inteiro  
- [Curso de PostgreSQL Backup/Restore 18 - Backup Completo](https://www.youtube.com/watch?v=VgJZkfZ7H8A&list=PLJduK3kNxbUY) — o backup físico completo  
- [Curso de PostgreSQL Backup/Restore 19 - Restauração Completa](https://www.youtube.com/watch?v=hGBex5pCHAw&list=PLJduK3kNxbUY) — a restauração física completa  

*Etapa 4 — PITR*
- [Aula 44 – PITR na prática: XID, WAL arquivado e ponto de parada](https://www.youtube.com/watch?v=fySnGuh1IAc&list=PLJduK3kNxbUY) — o PITR da etapa 4, na prática  

*Etapa 5 — Replicação assíncrona*
- [Aula 47 – Replicação por dentro: WAL, backup full, incrementais e split-brain](https://www.youtube.com/watch?v=QLINiGzj5cY&list=PLJduK3kNxbUY) — como a replicação funciona por dentro  
- [Aula 48 – Log shipping x streaming: latência, RPO, failover e failback](https://www.youtube.com/watch?v=nl3nCJ2iUKg&list=PLJduK3kNxbUY) — RPO, failover e failback  
- [Aula 49 – Criando uma réplica com pg_basebackup: provando que é só leitura](https://www.youtube.com/watch?v=XwDYcuta8DQ&list=PLJduK3kNxbUY) — a réplica nascendo com pg_basebackup  

*Etapa 6 — Replicação síncrona*
- [Aula 51 – Réplica fora do ar e réplica síncrona: o que acontece com o primário](https://www.youtube.com/watch?v=wvbYRaL7_10&list=PLJduK3kNxbUY) — o que acontece com o primário quando a réplica cai  

*Etapa 7 — Failover e switchover*
- [Aula 52 – Alta disponibilidade: janela de inconsistência, DNS e failover](https://www.youtube.com/watch?v=AwkQCTZyyXU&list=PLJduK3kNxbUY) — o conceito de alta disponibilidade por trás da etapa 7  
- [Aula 53 – Failover manual: promover a réplica, timeline e que ficou para trás](https://www.youtube.com/watch?v=c7_klZschnw&list=PLJduK3kNxbUY) — o failover manual, passo a passo  
- [Aula 54 – Split brain: dois masters ao mesmo tempo e por que usar testemunha](https://www.youtube.com/watch?v=Ym4PphgMjCE&list=PLJduK3kNxbUY) — o risco de dois primários e a testemunha  
- [Aula 55 – Pool de conexões e pgpool: trocar o banco sem derrubar a aplicação](https://www.youtube.com/watch?v=gOi6fsEUoFU&list=PLJduK3kNxbUY) — pgpool: trocar o banco sem derrubar a aplicação  
- [Curso de PostgreSQL Replicação 19 - Usando o Switchover](https://www.youtube.com/watch?v=Yo_BKYsYhJQ&list=PLJduK3kNxbUY) — o switchover planejado  
- [Curso de PostgreSQL Replicação 21 - Daemon Repmgrd](https://www.youtube.com/watch?v=InkMxVbeuAs&list=PLJduK3kNxbUY) — automação do failover com o repmgr  

*Etapa 9 — Particionamento*
- [Aula 59 – Como escalar um banco: scale up, scale out, partição e réplica](https://www.youtube.com/watch?v=6QLbhnJ7U70&list=PLJduK3kNxbUY) — scale up, scale out e partição  
- [Aula 60 – Particionamento: tablespace e partição por hash, lista e intervalo](https://www.youtube.com/watch?v=nAXIxMJbE8U&list=PLJduK3kNxbUY) — os tipos de partição: hash, lista e intervalo  
- [Aula 61 – Tabelas particionadas por lista: o custo dos índices](https://www.youtube.com/watch?v=rVtx3upHjWY&list=PLJduK3kNxbUY) — o custo dos índices ao particionar  

Deixe seu like e comentário nos vídeos do YouTube, isso ajuda e incentiva nosso trabalho.

---

## 📚 Material de apoio

* [🧠 Conceitos: WAL, backup e replicação](./docs/conceitos.md) — o texto que explica o **porquê** de tudo
* [📖 Glossário](./docs/glossario.md) — LSN, timeline, slot, RPO... em português claro
* [✅ Checklist do aluno](./docs/checklist.md) — para marcar o que já fez
* [🪟 Preparando o Windows](./docs/windows.md) — WSL2, Docker Desktop e `make`, passo a passo
* [🍎 Preparando o Mac](./docs/mac.md) — Docker Desktop, `make` e `git`, passo a passo
* [🐧 Preparando o Linux](./docs/linux.md) — Docker Engine, `make` e `git`, passo a passo
* [🔎 Validação por evidências](./docs/validacao_evidencia.md) — como provar que cada etapa funcionou
* [❓ FAQ de aula](./docs/faq.md) — erros comuns e como resolver
* [⌨️ Comandos](./docs/comandos.md) — todo `make` e o `docker` equivalente
* [👩‍💻 Perfis e responsabilidades](./docs/perfis.md) — quem faz o quê num time de dados

---

## 🧰 Comandos do dia a dia

```bash
make ajuda          # lista todos os comandos
make status         # o retrato do cluster (quem é primário, quem é réplica) e onde você parou
make psql n=replica1    # entra no banco de um nó
make carga t=30     # simula 30 segundos de vendas no primário
make conferir e=5   # fiz certo? confere a etapa 5, item por item
make cenario c=j1   # abre um chamado do dia a dia (make cenarios lista os 9)
make derruba        # para tudo, MANTENDO os dados (use ao fim da aula)
make subir          # volta de onde parou
make limpar         # para tudo e APAGA os dados (recomeça do zero)
make diagnostico    # relatório completo para mandar ao instrutor
```

---

## 🤝 Contribuição

Contribuições são bem-vindas! Abra uma *issue* ou envie um *pull request*.

Antes de enviar uma mudança nos roteiros, rode as duas conferências de quem
mantém o repositório (precisam de Python 3 na máquina; o aluno não precisa):

```bash
make testar-docs                    # links, âncoras, comandos citados, chamados (sem Docker)
make testar-trilha SIM=1            # APAGA o cluster: nada passa sem fazer, e a trilha inteira passa (~8 min)
make testar-cenarios SIM=1          # abre cada chamado e confere que não passa sem solução (~3 min)
```

O `seguir_trilha.py` roda cada bloco marcado com `<!-- rodar: ... -->` nos
READMEs, na ordem. Se um roteiro mandar o aluno fazer algo que não funciona,
ele quebra.

## 📜 Licença

Este projeto está licenciado sob a **Licença SUDOERS**.

---

# ➡️ Comece em [etapas/01_primario/README.md](./etapas/01_primario/README.md)
