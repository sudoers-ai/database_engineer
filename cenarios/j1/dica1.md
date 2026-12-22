**Dica 1: onde olhar.** A visão `pg_stat_activity` mostra cada sessão, o nome do programa
(`application_name`), a situação (`state`) e o que ela está esperando (`wait_event_type`).
A função `pg_blocking_pids(pid)` diz quem está segurando cada sessão.
