**Dica 3: como resolver.** No `replica1`:
`\copy (SELECT codigo, loja, valor, vendido_em FROM chamados.balcao WHERE codigo LIKE 'R1-%') TO '/backup/r1.csv' CSV`.
No `primario`: `\copy chamados.balcao (codigo, loja, valor, vendido_em) FROM '/backup/r1.csv' CSV`.
Depois: `make zerar n=replica1`, `SELECT pg_drop_replication_slot('replica1');` no `primario`, o
`pg_basebackup ... -R -C -S replica1` da seção 5.2 e `make reiniciar n=replica1`.
