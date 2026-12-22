# Duas lojas vendendo em servidores diferentes

**De:** Teresa, da Diretoria de Operações

> Houve uma pane de rede à noite e alguém do plantão promoveu a `replica1`, achando que o
> `primario` tinha caído. Não tinha. Desde então, parte das lojas grava num servidor e
> parte no outro, na tabela `chamados.balcao`. O `primario` continua sendo o servidor
> oficial. Junte tudo nele, **sem perder venda nem vender duas vezes**, e devolva o
> cluster ao normal.

**Está resolvido quando:** só o `primario` aceita escrita, as duas réplicas leem dele com
os slots delas, todas as vendas dos dois lados aparecem uma vez e a próxima venda grava
sem erro.

## Como resolver

1. Veja quem é quem: `make status`
2. **Antes de mexer no cluster**, salve o que só existe na `replica1`.
3. Junte no `primario` e reconstrua a `replica1` como réplica.
4. Confira: `make conferir c=s2`

<!-- videos:inicio -->
## 💡 Dica de apoio (grátis)

Esta dica é grátis: o material explica o conceito por trás do chamado, não a resposta.

- [DBRE com PostgreSQL | Aula 54 – Split brain: dois masters ao mesmo tempo e por que usar testemunha](https://www.youtube.com/watch?v=Ym4PphgMjCE)
<!-- videos:fim -->
