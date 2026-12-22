**Dica 3: como resolver.** Apague só o slot sem dono: `SELECT pg_drop_replication_slot('<nome>');`.
Depois, o teto, que vale com recarga:
`ALTER SYSTEM SET max_slot_wal_keep_size = '1GB';` e `SELECT pg_reload_conf();`.
