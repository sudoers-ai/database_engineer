# p2: vende, continua síncrono e aguenta uma réplica fora
p2_vende() {   # uma venda de teste que confirma de verdade em poucos segundos
  local out
  out=$(docker exec -i -e PGOPTIONS="-c statement_timeout=8s" dbe_primario timeout 20 psql -X -q -v ON_ERROR_STOP=1 -U sudoers -d liga_sudoers \
        -c "INSERT INTO chamados.vendas (origem) VALUES ('conferencia')" 2>&1) || return 1
  ! echo "$out" | grep -qiE 'synchronous|cancel'
}
[ -n "$(q primario "SHOW synchronous_standby_names")" ] && passou "há uma regra síncrona" \
  || falhou "o cluster ficou assíncrono: uma venda confirmada pode existir só no primário"
frouxo=$(q primario "SELECT (current_setting('synchronous_commit') IN ('off', 'local'))::int
  + (SELECT count(*) FROM pg_db_role_setting, unnest(setconfig) s WHERE s IN ('synchronous_commit=off', 'synchronous_commit=local'))")
[ "$frouxo" = 0 ] && passou "o synchronous_commit continua esperando a réplica" \
  || falhou "o synchronous_commit foi rebaixado: a venda confirma sem esperar réplica nenhuma"
p2_sincrona() { [ "$(q primario "SELECT count(*) > 0 FROM pg_stat_replication WHERE sync_state IN ('sync', 'quorum')")" = t ]; }
ate 10 p2_sincrona && passou "há réplica contando como síncrona" || falhou "nenhuma réplica conta como síncrona (veja sync_state em pg_stat_replication)"
for r in replica1 replica2; do
  ate 15 replica_ligada "$r" && passou "$r recebendo o WAL do primario" || falhou "$r não está recebendo o WAL do primario"
done
p2_vende && passou "uma venda nova confirma" || falhou "a venda continua sem confirmar"
if [ -z "$FALHAS" ]; then
  for r in replica1 replica2; do
    trap "docker start dbe_$r >/dev/null 2>&1" EXIT
    docker stop "dbe_$r" >/dev/null
    p2_vende && passou "com a $r desligada, a loja continua vendendo" || falhou "com a $r desligada, as vendas travam de novo"
    docker start "dbe_$r" >/dev/null
    trap - EXIT
    ate 40 replica_ligada "$r" || falhou "a $r não voltou a receber o WAL depois de religada"
  done
fi
