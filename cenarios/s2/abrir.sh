# s2: split-brain, com vendas diferentes usando os mesmos ids
precisa_replicas
marca_criar
q primario "DROP TABLE IF EXISTS chamados.balcao;
  CREATE TABLE chamados.balcao (id serial PRIMARY KEY, codigo text NOT NULL, loja text NOT NULL,
    valor numeric(10,2) NOT NULL, vendido_em timestamptz NOT NULL DEFAULT now());
  INSERT INTO chamados.balcao (codigo, loja, valor)
  SELECT 'PR-' || lpad(g::text, 5, '0'), (ARRAY['Centro', 'Norte', 'Sul'])[1 + g % 3], round((20 + random() * 400)::numeric, 2)
    FROM generate_series(1, 100) g" >/dev/null || recusa "Não consegui montar o problema."
# um checkpoint agora: é dele que o pg_rewind parte, e a replica1 tem de guardá-lo
q primario "CHECKPOINT" >/dev/null
ate 30 replicas_em_dia || recusa "As réplicas não alcançaram o primario: veja make status."
# a réplica promovida não pode arquivar no /backup/wal (a linha do tempo dela ficaria no arquivo)
q replica1 "ALTER SYSTEM SET archive_mode = 'off'" >/dev/null || recusa "Não consegui montar o problema (desligar o arquivamento da replica1)."
docker restart dbe_replica1 >/dev/null
ate 60 replica_ligada replica1 || recusa "A replica1 não voltou a ler o primario."
[ "$(q replica1 "SHOW archive_mode")" = off ] || recusa "Não consegui montar o problema (a replica1 voltou ainda arquivando)."
q replica1 "SELECT pg_promote(true, 60)" >/dev/null
[ "$(q replica1 "SELECT pg_is_in_recovery()")" = f ] || recusa "Não consegui montar o problema (a promoção)."
# cada lado vende por conta própria, a partir do mesmo id
venda() { echo "INSERT INTO chamados.balcao (id, codigo, loja, valor) SELECT 100 + g, '$1-' || lpad((100 + g)::text, 5, '0'), '$2', round((20 + random() * 400)::numeric, 2) FROM generate_series(1, $3) g; SELECT setval('chamados.balcao_id_seq', 100 + $3);"; }
q primario "$(venda PR Centro 30)" >/dev/null || recusa "Não consegui montar o problema."
q replica1 "$(venda R1 Norte 25)" >/dev/null || recusa "Não consegui montar o problema."
S2="SELECT string_agg(concat_ws('|', codigo, loja, valor, vendido_em), ',' ORDER BY codigo) FROM chamados.balcao"
guardar certo "$( { q primario "SELECT concat_ws('|', codigo, loja, valor, vendido_em) FROM chamados.balcao";
                   q replica1 "SELECT concat_ws('|', codigo, loja, valor, vendido_em) FROM chamados.balcao WHERE codigo LIKE 'R1-%'"; } \
                 | LC_ALL=C sort | md5sum | cut -d' ' -f1 )"
guardar subida "$(subida_de primario)"
