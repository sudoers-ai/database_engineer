# p1: tira o arquivo intruso (esteja onde estiver) e devolve o archive_command
precisa_primario
devolver_parametro archive_command || exit 1
if tem_dado intruso; then
  no primario "find /backup -type f -size 16M -exec sha256sum {} + | grep '^$(ler intruso) ' | cut -d' ' -f3- | xargs -r rm -f"
fi
q primario "DROP TABLE IF EXISTS chamados.batidas" >/dev/null
q primario "SELECT pg_switch_wal()" >/dev/null
ate 90 arquivo_em_dia || echo "  O arquivamento ainda não voltou: veja make logs n=primario"
marca_apagar
