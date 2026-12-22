**Dica 1: onde olhar.** A visão `pg_stat_archiver` diz qual segmento está falhando
(`last_failed_wal`). O log do `primario` mostra o comando que falhou. Leia o
`archive_command` (`SHOW archive_command;`) e pense em quando ele devolve erro.
