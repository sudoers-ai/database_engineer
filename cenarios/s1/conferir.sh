# s1: valores certos, trabalho preservado, produção intocada
[ "$(subida_de primario)" = "$(ler subida)" ] && passou "o primario não foi parado nem restaurado" \
  || falhou "o primario foi reiniciado: a volta no tempo é no restauracao, a produção só recebe o conserto (abra o chamado de novo)"
if [ "$(q primario "SELECT to_regclass('chamados.contratos') IS NOT NULL")" != t ]; then
  falhou "a tabela chamados.contratos não existe (abra o chamado de novo)"
else
  ruins=$(q primario "SELECT count(*) FROM chamados.contratos WHERE mensalidade = 9.90")
  [ "$ruins" = 0 ] && passou "nenhum contrato ficou com R$ 9,90" || falhou "$ruins contratos ainda com a mensalidade de R$ 9,90"
  r=$(q primario "SELECT (SELECT count(*) FROM chamados.contratos) || ' ' ||
    (SELECT count(*) FROM chamados.contratos WHERE id % 23 = 0 AND id <= 5100 AND situacao = 'ativo' AND mensalidade <> 189.90) || ' ' ||
    (SELECT count(*) FROM chamados.contratos WHERE ((id % 29 = 0 AND id <= 5100) OR (id % 17 = 0 AND id <= 5000)) AND situacao <> 'cancelado')")
  [ "$r" = "5150 0 0" ] && passou "upgrades, cancelamentos e contratos novos continuam valendo" \
    || falhou "parte do que foi feito depois do erro se perdeu (contratos, upgrades fora do lugar, cancelamentos desfeitos: $r)"
  if [ -z "$FALHAS" ]; then
    S1="SELECT md5(string_agg(concat_ws('|', id, id_pessoa, plano, mensalidade, situacao), ',' ORDER BY id)) FROM chamados.contratos"
    [ "$(q primario "$S1")" = "$(ler certo)" ] && passou "cada contrato tem o valor negociado de volta" \
      || falhou "há contrato com valor diferente do negociado: os valores vêm do backup, não de conta"
  fi
fi
if [ "$(container restauracao)" = running ] && no_ar restauracao; then
  [ "$(q restauracao "SHOW archive_mode")" = off ] && passou "o restauracao não arquiva por cima do WAL da produção" \
    || falhou "o restauracao está com archive_mode ligado: ele grava no mesmo arquivo da produção (seção 4.7)"
fi
arquivo_em_dia && passou "o arquivamento da produção segue em dia" || falhou "o arquivamento da produção está falhando (make logs n=primario)"
