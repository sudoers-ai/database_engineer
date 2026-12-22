# p2: devolve a regra de antes, religa as réplicas e apaga as vendas do chamado
precisa_primario
devolver_parametro synchronous_standby_names || exit 1
devolver_parametro synchronous_commit || exit 1
for r in replica1 replica2; do [ "$(container "$r")" = running ] || docker start "dbe_$r" >/dev/null; done
matar_sessoes loja
q primario "DROP TABLE IF EXISTS chamados.vendas" >/dev/null || exit 1
marca_apagar
