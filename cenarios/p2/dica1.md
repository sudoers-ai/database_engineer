**Dica 1: onde olhar.** Em `pg_stat_activity`, as vendas presas mostram o que estão esperando
em `wait_event`. Em `pg_stat_replication`, a coluna `sync_state` diz quem conta como
síncrona.
