# s3: apaga os eventos, o arquivo e a função (o seu chamados/s3.sql fica)
precisa_primario
q primario "DROP FUNCTION IF EXISTS chamados.manter_eventos(date)" >/dev/null
# o arquivo primeiro: as tabelas arquivadas usam a sequência da chamados.eventos
q primario "DROP SCHEMA IF EXISTS chamados_arquivo CASCADE" >/dev/null || exit 1
q primario "DROP TABLE IF EXISTS chamados.eventos" >/dev/null || exit 1
marca_apagar
