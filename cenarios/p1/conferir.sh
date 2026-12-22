# p1: arquivando de novo, nada perdido e a proteção intacta
if [ "$(q primario "SELECT current_setting('archive_mode') = 'on'")" != t ]; then
  falhou "o archive_mode não está ligado"
else
  cmd=$(q primario "SHOW archive_command")
  # primeiro: um segmento novo tem de chegar ao arquivo de sempre
  prova="conferir_$RANDOM$RANDOM"
  no primario "printf antigo > /backup/wal/$prova; printf novo > /tmp/$prova; printf novo2 > /tmp/$prova.2"
  c2=${cmd//%p//tmp/$prova.2}; c2=${c2//%f/$prova.2}
  grava=0
  no_prazo primario "cd \$PGDATA && { $c2 ; }" >/dev/null 2>&1; rc=$?
  [ $rc = 0 ] && [ "$(no primario "cat /backup/wal/$prova.2 2>/dev/null")" = novo2 ] && grava=1
  if [ $rc = 124 ]; then
    falhou "o archive_command não termina: passou de 20 s sem gravar o segmento em /backup/wal"
  elif [ "$grava" = 1 ]; then
    passou "o archive_command grava um segmento novo em /backup/wal"
    # a proteção: com um arquivo diferente no destino, o comando tem de falhar e não mexer nele
    c1=${cmd//%p//tmp/$prova}; c1=${c1//%f/$prova}
    no_prazo primario "cd \$PGDATA && { $c1 ; }" >/dev/null 2>&1; rc=$?
    if [ $rc = 124 ]; then
      falhou "com um arquivo diferente no destino, o archive_command fica parado em vez de falhar (passou de 20 s)"
    elif [ $rc != 0 ] && [ "$(no primario "cat /backup/wal/$prova 2>/dev/null")" = antigo ]; then
      passou "o arquivamento continua recusando sobrescrever um arquivo diferente"
    else
      falhou "o archive_command agora aceita um arquivo diferente com o mesmo nome: a proteção do arquivo se perdeu"
    fi
  else
    falhou "o archive_command não grava mais o segmento em /backup/wal: o arquivo da produção é lá"
  fi
  no primario "rm -f /backup/wal/$prova /backup/wal/$prova.2 /tmp/$prova /tmp/$prova.2"
  # em dia: um segmento novo chega ao arquivo
  q primario "INSERT INTO chamados.batidas SELECT now() FROM generate_series(1, 50)" >/dev/null
  atual=$(q primario "SELECT pg_walfile_name(pg_current_wal_lsn())")
  q primario "SELECT pg_switch_wal()" >/dev/null
  p1_chegou() { [ "$(q primario "SELECT last_archived_wal >= '$atual' FROM pg_stat_archiver")" = t ] && arquivo_em_dia; }
  if ate 40 p1_chegou; then passou "o arquivamento está em dia"
  else falhou "o arquivamento continua parado: veja pg_stat_archiver e make logs n=primario"; fi
  perdidos=0
  for s in $(ler segmentos); do
    [ "$(no primario "sha256sum /backup/wal/$s 2>/dev/null" | cut -d' ' -f1)" = "$(ler "sha_$s")" ] || perdidos=$((perdidos + 1))
  done
  [ "$perdidos" = 0 ] && passou "os segmentos que ficaram para trás estão inteiros no arquivo" \
    || falhou "$perdidos segmento(s) do período da falha não estão inteiros em /backup/wal: a volta no tempo ficou com um buraco"
  if no primario "find /backup -type f -size 16M -exec sha256sum {} + | grep -q '^$(ler intruso) '"; then
    passou "o que estava no caminho foi guardado para investigação"
  else
    falhou "o arquivo que estava no caminho foi apagado: era a evidência (abra o chamado de novo e mova, não apague)"
  fi
fi
