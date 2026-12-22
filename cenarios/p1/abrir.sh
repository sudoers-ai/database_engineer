# p1: um arquivo que não é deste servidor ocupa o nome do próximo segmento
precisa_arquivamento
marca_criar
guardar_parametro archive_command
q primario "CREATE TABLE IF NOT EXISTS chamados.batidas (em timestamptz)" >/dev/null
bate() { q primario "INSERT INTO chamados.batidas SELECT now() FROM generate_series(1, 200)" >/dev/null; }
bate
seg=$(q primario "SELECT pg_walfile_name(pg_current_wal_lsn())")
no primario "head -c 16777216 /dev/urandom > /backup/wal/$seg" || recusa "Não consegui montar o problema."
guardar intruso "$(no primario "sha256sum /backup/wal/$seg" | cut -d' ' -f1)"
segs="$seg"
q primario "SELECT pg_switch_wal()" >/dev/null
for i in 1 2 3; do
  bate
  segs="$segs $(q primario "SELECT pg_walfile_name(pg_current_wal_lsn())")"
  q primario "SELECT pg_switch_wal()" >/dev/null
done
guardar segmentos "$segs"
for s in $segs; do guardar "sha_$s" "$(no primario "sha256sum \$PGDATA/pg_wal/$s" | cut -d' ' -f1)"; done
p1_falhando() { [ "$(q primario "SELECT last_failed_wal FROM pg_stat_archiver")" = "$seg" ]; }
ate 90 p1_falhando || recusa "Não consegui montar o problema (o arquivamento não chegou a falhar)."
