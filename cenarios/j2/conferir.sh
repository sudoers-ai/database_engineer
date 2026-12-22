# j2: os apagados voltaram e o dia de hoje continua
if [ "$(q primario "SELECT to_regclass('chamados.cupons') IS NOT NULL")" != t ]; then
  falhou "a tabela chamados.cupons não existe (abra o chamado de novo)"
else
  faltam=$(q primario "SELECT count(*) FROM unnest(ARRAY[$(ler apagados)]) a(id) WHERE NOT EXISTS (SELECT 1 FROM chamados.cupons c WHERE c.id = a.id)")
  sumiram=$(q primario "SELECT count(*) FROM unnest(ARRAY[$(ler hoje)]) a(id) WHERE NOT EXISTS (SELECT 1 FROM chamados.cupons c WHERE c.id = a.id)")
  [ "$faltam" = 0 ] && passou "os cupons apagados voltaram" || falhou "ainda faltam $faltam cupons apagados"
  [ "$sumiram" = 0 ] && passou "os cupons criados hoje continuam lá" || falhou "$sumiram cupons criados hoje sumiram: o backup é de ontem"
  if [ "$faltam" = 0 ] && [ "$sumiram" = 0 ]; then
    agora=$(q primario "SELECT md5(string_agg(concat_ws('|', id, codigo, id_pessoa, desconto, situacao), ',' ORDER BY id)) FROM chamados.cupons")
    [ "$agora" = "$(ler certo)" ] && passou "cada cupom está como deveria, inclusive os usados hoje" \
      || falhou "há cupom diferente do que deveria ser (um cupom usado hoje voltou a ativo, ou há linha a mais)"
  fi
fi
