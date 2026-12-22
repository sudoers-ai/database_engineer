**Dica 3: como resolver.** Ache o bloqueador:
`SELECT pid, application_name, state, pg_blocking_pids(pid) FROM pg_stat_activity WHERE datname = 'liga_sudoers';`
O `pg_cancel_backend` não adianta numa sessão parada (não há comando rodando para cancelar).
Encerre **só** a sessão que bloqueia, com `SELECT pg_terminate_backend(<pid>);`. O reajuste
segue sozinho: não rode o `UPDATE` de novo.
