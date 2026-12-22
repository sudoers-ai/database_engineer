**Dica 2: o que está errado.** O comando se recusa a sobrescrever um arquivo diferente que
já tenha o mesmo nome no arquivo. Olhe em `/backup/wal` o arquivo do segmento que falha e
compare com o de `$PGDATA/pg_wal`. Ele não veio deste servidor.
