# p3: desmonta a assinatura do chamado, a publicação, o slot e as duas tabelas
precisa_primario
precisa_no_ar logico
for s in $(q logico "SELECT subname FROM pg_subscription WHERE 'pub_bi_entregas' = ANY(subpublications)"); do
  q logico "ALTER SUBSCRIPTION $s DISABLE" >/dev/null
  q logico "ALTER SUBSCRIPTION $s SET (slot_name = NONE)" >/dev/null
  q logico "DROP SUBSCRIPTION $s" >/dev/null || exit 1
done
p3_solto() { [ "$(q primario "SELECT count(*) FROM pg_replication_slots WHERE slot_name = 'sub_bi_entregas' AND active")" = 0 ]; }
ate 30 p3_solto
q primario "SELECT pg_drop_replication_slot(slot_name) FROM pg_replication_slots WHERE slot_name = 'sub_bi_entregas'" >/dev/null
q primario "DROP PUBLICATION IF EXISTS pub_bi_entregas" >/dev/null
q primario "DROP TABLE IF EXISTS chamados.entregas" >/dev/null || exit 1
q primario "REVOKE USAGE ON SCHEMA chamados FROM replicador" >/dev/null 2>&1 || true
q logico "DROP TABLE IF EXISTS chamados.entregas" >/dev/null
q logico "DROP SCHEMA IF EXISTS chamados" >/dev/null 2>&1 || true
marca_apagar
