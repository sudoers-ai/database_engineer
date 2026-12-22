# O reajuste de preços não termina

**De:** Bruno, de Produto

> Disparei o reajuste de 5% hoje cedo e ele continua rodando. A tela do catálogo mostra
> o preço antigo. Faça o reajuste entrar. Atenção: o relatório da diretoria também está
> rodando e **não pode ser interrompido**, e o servidor não pode ser reiniciado, porque
> a loja está vendendo.

**Está resolvido quando:** o reajuste entra uma única vez, o relatório da diretoria
continua rodando e o servidor não foi reiniciado.

## Como resolver

1. Entre no banco: `make psql n=primario`
2. Veja o que está rodando e quem está esperando quem.
3. Resolva mexendo só em quem precisa.
4. Confira: `make conferir c=j1`

A tabela do reajuste é a `chamados.tabela_precos`.

<!-- videos:inicio -->
## 💡 Dica de apoio (grátis)

Esta dica é grátis: o material explica o conceito por trás do chamado, não a resposta.

- [DBRE com PostgreSQL | Aula 25 – Isolamento e lock na prática: achando a transação travada](https://www.youtube.com/watch?v=7GVTNMD6Vk8)
<!-- videos:fim -->
