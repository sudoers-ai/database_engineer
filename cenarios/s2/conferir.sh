# s2: um primário só, réplicas de volta, nada perdido e a próxima venda grava
[ "$(subida_de primario)" = "$(ler subida)" ] && [ "$(q primario "SELECT pg_is_in_recovery()")" = f ] \
  && passou "o primario segue como o servidor oficial" \
  || falhou "o primario foi parado ou refeito: ele é o servidor oficial (abra o chamado de novo)"
for r in replica1 replica2; do
  if ate 15 replica_ligada "$r"; then passou "$r é réplica do primario, com o slot dela"
  else falhou "$r não é réplica do primario com o slot $r (make status)"; fi
done
certo=$(q primario "SELECT concat_ws('|', codigo, loja, valor, vendido_em) FROM chamados.balcao" | LC_ALL=C sort | md5sum | cut -d' ' -f1)
r=$(q primario "SELECT count(*) || ' ' || count(*) - count(DISTINCT codigo) FROM chamados.balcao")
if [ "$certo" = "$(ler certo)" ]; then passou "as vendas dos dois lados estão no primario, uma vez cada (${r%% *} vendas)"
else falhou "as vendas não batem: ${r%% *} no primario (${r##* } repetidas); o certo são todas as dos dois lados, uma vez cada"; fi
if [ -z "$FALHAS" ]; then
  n=$(q primario "SELECT count(*) FROM chamados.balcao")
  igual=1
  ate 20 replicas_em_dia || igual=0
  for r in replica1 replica2; do [ "$(q "$r" "SELECT count(*) FROM chamados.balcao")" = "$n" ] || igual=0; done
  [ "$igual" = 1 ] && passou "as duas réplicas têm as mesmas vendas" || falhou "as réplicas não têm as mesmas vendas que o primario"
  if q_sessao primario >/dev/null <<'SQL'
BEGIN;
INSERT INTO chamados.balcao (codigo, loja, valor) VALUES ('conferencia', 'Sul', 1);
ROLLBACK;
SQL
  then passou "a próxima venda grava sem erro"
  else falhou "a próxima venda dá erro de id repetido: a sequência ficou atrás das vendas que você juntou"; fi
fi
