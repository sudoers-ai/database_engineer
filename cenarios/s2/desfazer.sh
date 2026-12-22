# s2: apaga as vendas do chamado e devolve a replica1 como réplica do primario
precisa_primario
if tem_dado token; then
  if ! replica_ligada replica1 || [ "$(q replica1 "SHOW archive_mode")" != "$(q primario "SHOW archive_mode")" ]; then
    refazer_replica replica1 || { echo "  Não consegui refazer a replica1: veja docs/faq.md, Quebrei as réplicas, e repita make cenario c=0"; exit 1; }
  fi
  [ "$(container replica2)" = running ] || docker start dbe_replica2 >/dev/null
fi
q primario "DROP TABLE IF EXISTS chamados.balcao" >/dev/null || exit 1
no primario "rm -f /backup/r1.csv"
marca_apagar
