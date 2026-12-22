# j3: um slot sem consumidor, sem teto, segurando WAL
precisa_replicas
[ "$(q primario "SELECT count(*) FROM pg_replication_slots WHERE slot_name NOT IN ('replica1', 'replica2', 'bi_relatorios') AND NOT active")" = 0 ] \
  || recusa "Há um slot parado no primario, de um exercício seu (pg_replication_slots). Apague-o antes de abrir este chamado."
marca_criar
guardar_parametro max_slot_wal_keep_size
q primario "ALTER SYSTEM SET max_slot_wal_keep_size = -1" >/dev/null
q primario "SELECT pg_reload_conf()" >/dev/null
q primario "SELECT pg_create_physical_replication_slot('bi_relatorios', true)" >/dev/null || recusa "Não consegui montar o problema."
for i in 1 2 3 4; do
  q primario "DROP TABLE IF EXISTS chamados.lote_bi; CREATE TABLE chamados.lote_bi AS SELECT g, repeat(md5(g::text), 20) AS t FROM generate_series(1, 25000) g" >/dev/null
  q primario "SELECT pg_switch_wal()" >/dev/null
done
q primario "DROP TABLE chamados.lote_bi" >/dev/null
q primario "CHECKPOINT" >/dev/null
