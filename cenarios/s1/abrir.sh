# s1: backup base, um dia de trabalho, um UPDATE largo demais e mais trabalho
precisa_arquivamento
marca_criar
# fica depois do make cenario c=0: o make conferir e=4 precisa saber que o s1 usou o restauracao
date +%Y-%m-%dT%H:%M:%S > "$ESTADO/s1.historico"
q primario "DROP TABLE IF EXISTS chamados.contratos;
  CREATE TABLE chamados.contratos (id integer PRIMARY KEY, id_pessoa bigint NOT NULL, plano text NOT NULL,
    mensalidade numeric(8,2) NOT NULL, situacao text NOT NULL);
  INSERT INTO chamados.contratos
  SELECT g, 1 + g % 500, (ARRAY['Bronze', 'Prata', 'Ouro'])[1 + g % 3],
         round((40 + 30 * (g % 3) + random() * 25)::numeric, 2), 'ativo' FROM generate_series(1, 5000) g" >/dev/null \
  || recusa "Não consegui criar os contratos."
no primario "rm -rf /backup/chamados/s1 && mkdir -p /backup/chamados/s1 &&
  pg_basebackup -U sudoers -D /backup/chamados/s1/base -X stream -c fast" || recusa "Não consegui tirar o backup base."
# antes do erro
q primario "UPDATE chamados.contratos SET mensalidade = round(mensalidade * 1.08, 2) WHERE plano = 'Prata'" >/dev/null
q primario "UPDATE chamados.contratos SET situacao = 'cancelado' WHERE id % 17 = 0" >/dev/null
q primario "INSERT INTO chamados.contratos SELECT g, 1 + g % 500, 'Bronze', round((40 + random() * 25)::numeric, 2), 'ativo' FROM generate_series(5001, 5100) g" >/dev/null
# o trabalho de depois (o mesmo SQL serve para saber o resultado certo, sem o erro)
DEPOIS="UPDATE chamados.contratos SET plano = 'Ouro', mensalidade = 189.90 WHERE id % 23 = 0 AND situacao = 'ativo';
  UPDATE chamados.contratos SET situacao = 'cancelado' WHERE id % 29 = 0;
  INSERT INTO chamados.contratos SELECT g, 1 + g % 500, 'Prata', 99.90, 'ativo' FROM generate_series(5101, 5150) g;"
S1="SELECT md5(string_agg(concat_ws('|', id, id_pessoa, plano, mensalidade, situacao), ',' ORDER BY id)) FROM chamados.contratos"
guardar certo "$(q_sessao primario <<SQL
BEGIN;
$DEPOIS
$S1;
ROLLBACK;
SQL
)"
q primario "UPDATE chamados.contratos SET mensalidade = 9.90 WHERE situacao = 'ativo'" >/dev/null || recusa "Não consegui montar o problema."
for t in "UPDATE chamados.contratos SET plano = 'Ouro', mensalidade = 189.90 WHERE id % 23 = 0 AND situacao = 'ativo'" \
         "UPDATE chamados.contratos SET situacao = 'cancelado' WHERE id % 29 = 0" \
         "INSERT INTO chamados.contratos SELECT g, 1 + g % 500, 'Prata', 99.90, 'ativo' FROM generate_series(5101, 5150) g"; do
  q primario "$t" >/dev/null || recusa "Não consegui montar o problema."
done
guardar subida "$(subida_de primario)"
q primario "SELECT pg_switch_wal()" >/dev/null
ate 90 arquivo_em_dia || recusa "O arquivamento não acompanhou: veja make logs n=primario."
