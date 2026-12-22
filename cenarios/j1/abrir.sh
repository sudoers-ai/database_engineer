# j1: um programa esquecido em transação segura o reajuste; um relatório inocente roda ao lado
precisa_primario
marca_criar
q primario "DROP TABLE IF EXISTS chamados.tabela_precos, chamados.precos_antes, chamados.reajustes;
  CREATE TABLE chamados.tabela_precos AS SELECT id AS id_produto, valor_unit AS preco FROM public.produtos;
  ALTER TABLE chamados.tabela_precos ADD PRIMARY KEY (id_produto);
  CREATE TABLE chamados.precos_antes AS SELECT * FROM chamados.tabela_precos;
  CREATE TABLE chamados.reajustes (id serial PRIMARY KEY, percentual numeric NOT NULL, aplicado_em timestamptz DEFAULT now())" >/dev/null \
  || recusa "Não consegui criar as tabelas do chamado."
guardar subida "$(subida_de primario)"
sessao_parada planilha_precos "BEGIN; UPDATE chamados.tabela_precos SET preco = preco WHERE id_produto BETWEEN 1 AND 20;"
j1_estado() { [ "$(q primario "SELECT count(*) FROM pg_stat_activity WHERE application_name = '$1' AND $2")" = 1 ]; }
ate 20 j1_estado planilha_precos "state = 'idle in transaction'" || recusa "Não consegui montar o problema (a sessão parada)."
sessao reajuste_precos "BEGIN;
  UPDATE chamados.tabela_precos SET preco = round(preco * 1.05, 2) WHERE id_produto <= 50;
  INSERT INTO chamados.reajustes (percentual) VALUES (5);
  COMMIT;"
sessao relatorio_diretoria "BEGIN; SELECT count(*) FROM chamados.tabela_precos; SELECT pg_sleep(86401); COMMIT;"
ate 20 j1_estado reajuste_precos "wait_event_type = 'Lock'" || recusa "Não consegui montar o problema (o reajuste esperando)."
ate 20 j1_estado relatorio_diretoria "query LIKE '%pg_sleep%'" || recusa "Não consegui montar o problema (o relatório)."
guardar pid_relatorio "$(q primario "SELECT pid FROM pg_stat_activity WHERE application_name = 'relatorio_diretoria'")"
