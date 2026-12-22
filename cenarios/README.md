# 🚨 Os chamados do dia a dia: como são feitos

> ⬅️ [README principal](../README.md)

Para quem mantém o repositório. O aluno usa só os comandos do README.

## Um chamado é uma pasta

| Arquivo | O que é |
|---|---|
| `chamado.md` | o pedido: `# Título`, `**De:** quem pediu`, o que é "resolvido" e o passo a passo |
| `dica1.md` a `dica3.md` | onde olhar, o que está errado, como resolver |
| `abrir.sh` | cria o problema; chama `recusa "…"` quando falta um pré-requisito |
| `desfazer.sh` | desfaz o que o `abrir.sh` fez (o `make cenario c=0` usa) |
| `conferir.sh` | chama `passou "…"` e `falhou "…"` para cada coisa que precisa estar certa |
| `consulta.sql` | o modelo do arquivo que o aluno escreve: o `make cenario` copia para `chamados/<c>.sql` |

Os três `.sh` rodam dentro do motor, `scripts/cenario.sh`, com as funções de
`scripts/comum.sh` e `scripts/chamados.sh`: `q <nó> "<sql>"`, `q_sessao`, `no <nó>`,
`no_prazo`, `precisa_primario`, `precisa_replicas`, `precisa_arquivamento`, `guardar`/`ler`
(o estado do chamado), `marca_criar`, `guardar_parametro`/`devolver_parametro`,
`sessao`, `sessao_parada` e `refazer_replica`.

## As regras

* **Um chamado aberto de cada vez:** todos mexem no mesmo cluster. Abrir outro
  depois de resolver desfaz o anterior sozinho.
* **Só vale com o chamado aberto**, e no mesmo banco: `marca_criar` grava uma marca
  que a conferência compara. `make limpar` esquece o que estava aberto.
* **Nenhum atalho resolve.** `make gabarito-replicas` se recusa com um chamado aberto
  sem solução; reiniciar os nós não fecha chamado.
* **O resto do cluster continua de pé:** os objetos ficam no schema `chamados`, e o
  `desfazer.sh` devolve os parâmetros como estavam.
* **A última linha diz o que falta**, em português: é ela que a Jornada mostra.
* **O que o aluno escreveu tem limite de tempo** quando a conferência o roda: comando
  de shell com `no_prazo` (20 s; o 124 nunca conta como recusa), SQL com
  `statement_timeout`, que um `WHEN OTHERS` não engole. Nunca mate um processo
  dentro do nó por sinal: o órfão dele faz o PostgreSQL reiniciar.
* **O repositório não sabe de tokens.** O relógio, o preço das dicas e os tokens de
  conhecimento são da Jornada.
* **Sem solução aqui:** o repositório é público. As soluções ficam num lugar privado.

## Testar

```bash
make testar-trilha SIM=1            # deixa o cluster com a trilha feita (APAGA o que houver)
make testar-cenarios SIM=1          # abre, reprova, pede as 3 dicas e desfaz cada chamado
make testar-cenarios s=PASTA SIM=1  # e roda PASTA/<c>.sh (a solução) e confere que passa
```

Com `s=PASTA`, cada `PASTA/<c>.errada*.sh` (uma solução errada ou pela metade) roda
antes da certa e precisa ser **recusada**; depois de cada uma, o chamado é aberto de
novo. Se existir `PASTA/<c>.limpar.sh`, ele roda depois de cada solução. O teste
guarda e devolve o estado do aluno. `CHAMADOS="j1 s2"` testa só os citados.
