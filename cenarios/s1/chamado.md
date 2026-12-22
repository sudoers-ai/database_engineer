# As mensalidades viraram R$ 9,90

**De:** Rafaela, da Controladoria

> Alguém rodou uma promoção hoje e ela pegou quase todos os contratos ativos: a
> mensalidade de cada um virou R$ 9,90. Cada contrato tem um valor negociado, que só o
> banco sabe. Ninguém anotou a hora nem marcou ponto de restauração. Depois do erro a
> equipe continuou trabalhando: houve upgrades, cancelamentos e contratos novos, e
> **nada disso pode se perder**. A produção não pode parar.

**Está resolvido quando:** cada contrato tem a mensalidade certa, o que foi feito depois
do erro continua valendo e o `primario` não foi parado nem restaurado.

## Como resolver

1. Olhe os contratos: `make psql n=primario`, tabela `chamados.contratos`.
2. Há um backup base tirado antes de tudo, em `/backup/chamados/s1/base`, e o arquivo de
   WAL em `/backup/wal`.
3. Use o `restauracao` como oficina (`make zerar n=restauracao` o esvazia).
4. Traga de volta só o que o erro estragou.
5. Confira: `make conferir c=s1`
