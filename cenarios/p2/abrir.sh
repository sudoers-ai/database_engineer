# p2: a regra síncrona pede duas confirmações e um dos nomes não existe
precisa_replicas
marca_criar
guardar_parametro synchronous_standby_names
guardar_parametro synchronous_commit
q primario "DROP TABLE IF EXISTS chamados.vendas;
  CREATE TABLE chamados.vendas (id serial PRIMARY KEY, origem text NOT NULL, em timestamptz DEFAULT now())" >/dev/null || recusa "Não consegui montar o problema."
q primario "ALTER SYSTEM SET synchronous_standby_names = 'ANY 2 (replica1, replica_bi)'" >/dev/null
q primario "SELECT pg_reload_conf()" >/dev/null
sleep 2
for i in 1 2 3; do sessao loja "INSERT INTO chamados.vendas (origem) VALUES ('loja')"; done
p2_presas() { [ "$(q primario "SELECT count(*) FROM pg_stat_activity WHERE application_name = 'loja' AND wait_event = 'SyncRep'")" = 3 ]; }
ate 20 p2_presas || recusa "Não consegui montar o problema (as vendas presas)."
