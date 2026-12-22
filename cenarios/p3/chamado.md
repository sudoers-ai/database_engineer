# O painel do BI parou no tempo

**De:** Bianca, de Dados & BI

> O painel de entregas lê a tabela `chamados.entregas` no servidor novo (`logico`), que
> recebe os dados do `primario` por replicação lógica. Há um bom tempo nada muda lá,
> mas a logística continua registrando. Faça o painel voltar a acompanhar a produção,
> **sem perder linha** e sem desfazer o que a logística mudou na tabela dela.

**Está resolvido quando:** a tabela do `logico` fica igual à do `primario`, linha por
linha, e uma entrega nova chega lá sozinha.

## Como resolver

1. Olhe o log do destino: `make logs n=logico`
2. Compare a tabela nos dois nós: `make psql n=primario` e `make psql n=logico`
3. Conserte um erro, olhe o log de novo.
4. Confira: `make conferir c=p3`

A publicação é a `pub_bi_entregas` e a assinatura é a `sub_bi_entregas`.
