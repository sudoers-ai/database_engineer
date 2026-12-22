# Os eventos não têm retenção nem partição para o mês que vem

**De:** Gabriela, de Governança

> A tabela `chamados.eventos` é particionada por mês, mas ninguém cuida dela: as partições
> pararam de ser criadas, o que é novo está caindo na partição `DEFAULT` e dados com mais
> de um ano continuam no ar. Quero uma rotina que eu possa rodar todo mês, sem pensar:
>
> * cria as partições do mês corrente e dos **3 seguintes**, e tira da `DEFAULT` o que
>   estiver lá, cada evento na partição do seu mês;
> * deixa no ar o mês corrente e os **12 anteriores**; o que for mais antigo vai, como
>   tabela inteira, para o schema `chamados_arquivo` (arquivado, não apagado);
> * pode rodar duas vezes seguidas sem erro, e funciona também no mês que vem.

**Está resolvido quando:** a função `chamados.manter_eventos(hoje date)` faz isso, nenhum
evento se perde e a partição `DEFAULT` continua existindo, vazia.

## Como resolver

1. Olhe a tabela: `make psql n=primario`, `\d+ chamados.eventos`
2. Escreva a função em `chamados/s3.sql` (o arquivo já vem começado).
3. Instale: `make sql n=primario f=chamados/s3.sql`
4. Rode para hoje: `SELECT chamados.manter_eventos(current_date);`
5. Confira: `make conferir c=s3`

A conferência chama a sua função com outras datas, dentro de uma transação que ela desfaz.

<!-- videos:inicio -->
## 💡 Dica de apoio (grátis)

Esta dica é grátis: o material explica o conceito por trás do chamado, não a resposta.

- [DBRE com PostgreSQL | Aula 60 – Particionamento: tablespace e partição por hash, lista e intervalo](https://www.youtube.com/watch?v=nAXIxMJbE8U)
- [DBRE com PostgreSQL | Aula 61 – Tabelas particionadas por lista: o custo dos índices](https://www.youtube.com/watch?v=rVtx3upHjWY)
<!-- videos:fim -->
