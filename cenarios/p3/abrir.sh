# p3: coluna nova só na origem e linhas gravadas direto no destino
precisa_primario
precisa_no_ar logico
[ "$(q primario "SELECT current_setting('wal_level') = 'logical'")" = t ] \
  && [ "$(q primario "SELECT count(*) FROM pg_roles WHERE rolname = 'replicador'")" = 1 ] \
  || recusa "Este chamado vem depois da etapa 8: wal_level = logical e o usuário replicador. Confira com: make conferir e=8"
marca_criar
TAB="id integer PRIMARY KEY, id_pedido integer NOT NULL, situacao text NOT NULL, atualizado_em timestamptz NOT NULL DEFAULT now()"
q primario "DROP TABLE IF EXISTS chamados.entregas;
  CREATE TABLE chamados.entregas ($TAB);
  INSERT INTO chamados.entregas (id, id_pedido, situacao)
  SELECT g, 1000 + g, (ARRAY['separando', 'a caminho', 'entregue'])[1 + g % 3] FROM generate_series(1, 500) g;
  GRANT USAGE ON SCHEMA chamados TO replicador;
  GRANT SELECT ON chamados.entregas TO replicador;
  CREATE PUBLICATION pub_bi_entregas FOR TABLE chamados.entregas" >/dev/null || recusa "Não consegui montar a origem."
q logico "CREATE SCHEMA IF NOT EXISTS chamados" >/dev/null
q logico "DROP TABLE IF EXISTS chamados.entregas; CREATE TABLE chamados.entregas ($TAB)" >/dev/null || recusa "Não consegui montar o destino."
q logico "CREATE SUBSCRIPTION sub_bi_entregas CONNECTION 'host=primario port=5432 dbname=liga_sudoers user=replicador password=replica123' PUBLICATION pub_bi_entregas" >/dev/null \
  || recusa "Não consegui criar a assinatura."
p3_copiada() { [ "$(q logico "SELECT count(*) FROM chamados.entregas")" = 500 ] && [ "$(q logico "SELECT bool_and(srsubstate = 'r') FROM pg_subscription_rel")" = t ]; }
ate 60 p3_copiada || recusa "Não consegui montar o problema (a cópia inicial)."
q logico "INSERT INTO chamados.entregas (id, id_pedido, situacao) VALUES (503, 0, 'teste_bi'), (517, 0, 'teste_bi'), (531, 0, 'teste_bi')" >/dev/null
q primario "ALTER TABLE chamados.entregas ADD COLUMN transportadora text" >/dev/null
q primario "INSERT INTO chamados.entregas (id, id_pedido, situacao, transportadora)
  SELECT g, 1000 + g, 'separando', (ARRAY['Barato Fretes', 'Rota Sul', 'Liga Express'])[1 + g % 3] FROM generate_series(501, 540) g" >/dev/null
q primario "UPDATE chamados.entregas SET situacao = 'entregue', atualizado_em = now() WHERE id % 50 = 0 AND id <= 500" >/dev/null
guardar certo "$(q primario "SELECT md5(string_agg(concat_ws('|', id, id_pedido, situacao, transportadora, atualizado_em), ',' ORDER BY id)) FROM chamados.entregas")"
p3_quebrada() { [ "$(q logico "SELECT coalesce(sum(apply_error_count), 0) > 0 FROM pg_stat_subscription_stats")" = t ]; }
ate 60 p3_quebrada || recusa "Não consegui montar o problema (a replicação não chegou a falhar)."
