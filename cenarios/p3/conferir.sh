# p3: origem intacta, destino igual e a assinatura viva
precisa_no_ar logico
P3="SELECT md5(string_agg(concat_ws('|', id, id_pedido, situacao, transportadora, atualizado_em), ',' ORDER BY id)) FROM chamados.entregas"
[ "$(q primario "$P3")" = "$(ler certo)" ] && passou "a tabela da produção continua como a logística deixou" \
  || falhou "a tabela do primario foi alterada: o problema está no destino (abra o chamado de novo)"
[ "$(q logico "SELECT count(*) FROM pg_subscription WHERE subname = 'sub_bi_entregas' AND subenabled")" = 1 ] \
  && passou "a assinatura sub_bi_entregas está ligada" || falhou "a assinatura sub_bi_entregas não existe ou está desligada"
p3_igual() { [ "$(q logico "$P3")" = "$(ler certo)" ]; }
if ate 30 p3_igual; then passou "o logico está igual ao primario, linha por linha"
else falhou "o logico ainda difere do primario: $(q logico "SELECT count(*) FROM chamados.entregas") linhas lá, $(q primario "SELECT count(*) FROM chamados.entregas") na produção"; fi
if [ -z "$FALHAS" ]; then
  q primario "INSERT INTO chamados.entregas (id, id_pedido, situacao) VALUES (900001, 900001, 'conferencia')" >/dev/null
  p3_chegou() { [ "$(q logico "SELECT count(*) FROM chamados.entregas WHERE id = 900001")" = "$1" ]; }
  if ate 30 p3_chegou 1; then passou "uma entrega nova chega sozinha ao logico"
  else falhou "uma entrega nova não chega ao logico: a assinatura não está aplicando (make logs n=logico)"; fi
  q primario "DELETE FROM chamados.entregas WHERE id = 900001" >/dev/null
  ate 30 p3_chegou 0 || falhou "a exclusão não chegou ao logico (make logs n=logico)"
fi
