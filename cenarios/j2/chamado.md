# Sumiram cupons da campanha

**De:** Marina, de Marketing

> Fiz uma limpeza hoje e apaguei cupons que ainda valiam. Temos o backup de ontem à
> noite: `/backup/chamados/j2/cupons_ontem.dump`. Traga de volta o que sumiu, mas
> **sem perder o que aconteceu hoje**: entraram cupons novos e outros foram usados.

**Está resolvido quando:** os cupons apagados voltam como eram, e os cupons de hoje
continuam como estão.

## Como resolver

1. Veja a tabela hoje: `make psql n=primario`, `SELECT count(*) FROM chamados.cupons;`
2. O backup é um dump no formato custom: trabalhe dentro do nó (`make bash n=primario`).
3. Restaure num lugar **à parte** e traga só o que falta.
4. Confira: `make conferir c=j2`
