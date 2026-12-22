# j2: dump de ontem, trabalho de hoje e um DELETE largo demais
precisa_primario
marca_criar
q primario "DROP TABLE IF EXISTS chamados.cupons;
  CREATE TABLE chamados.cupons (
    id serial PRIMARY KEY, codigo text NOT NULL UNIQUE, id_pessoa bigint NOT NULL,
    desconto numeric(4,2) NOT NULL, situacao text NOT NULL);
  INSERT INTO chamados.cupons (codigo, id_pessoa, desconto, situacao)
  SELECT 'LIGA-' || upper(substr(md5(random()::text || g), 1, 10)), 1 + floor(random() * 500)::int,
         5 + floor(random() * 20)::int, CASE WHEN g % 5 = 0 THEN 'usado' ELSE 'ativo' END
    FROM generate_series(1, 3000) g" >/dev/null || recusa "Não consegui criar os cupons."
no primario "rm -rf /backup/chamados/j2 && mkdir -p /backup/chamados/j2 &&
  pg_dump -U sudoers -Fc -n chamados --exclude-table=chamados.marca -f /backup/chamados/j2/cupons_ontem.dump liga_sudoers" \
  || recusa "Não consegui gravar o backup de ontem."
# hoje: cupons usados, cupons novos e, por fim, o DELETE
q primario "UPDATE chamados.cupons SET situacao = 'usado' WHERE situacao = 'ativo' AND id % 7 = 0;
  INSERT INTO chamados.cupons (codigo, id_pessoa, desconto, situacao)
  SELECT 'HOJE-' || upper(substr(md5(random()::text || g), 1, 10)), 1 + floor(random() * 500)::int, 10, 'ativo'
    FROM generate_series(1, 120) g" >/dev/null || recusa "Não consegui montar o dia de hoje."
guardar certo "$(q primario "SELECT md5(string_agg(concat_ws('|', id, codigo, id_pessoa, desconto, situacao), ',' ORDER BY id)) FROM chamados.cupons")"
guardar hoje "$(q primario "SELECT string_agg(id::text, ',') FROM chamados.cupons WHERE codigo LIKE 'HOJE-%'")"
guardar apagados "$(q primario "WITH x AS (DELETE FROM chamados.cupons WHERE situacao = 'ativo' AND id % 3 = 0 AND codigo LIKE 'LIGA-%' RETURNING id)
  SELECT string_agg(id::text, ',') FROM x")"
