**Dica 3: como resolver.** No terminal do `primario`:
`createdb -U sudoers cupons_ontem`, depois `pg_restore -U sudoers -d cupons_ontem /backup/chamados/j2/cupons_ontem.dump`.
Exporte com `\copy (SELECT * FROM chamados.cupons) TO '/tmp/cupons.csv' CSV` no banco da cópia; no banco
`liga_sudoers`, carregue numa tabela temporária (`CREATE TEMP TABLE ontem (LIKE chamados.cupons)`,
`\copy ontem FROM '/tmp/cupons.csv' CSV`) e faça
`INSERT INTO chamados.cupons SELECT * FROM ontem ON CONFLICT (id) DO NOTHING;`. Ao terminar, `dropdb cupons_ontem`.
