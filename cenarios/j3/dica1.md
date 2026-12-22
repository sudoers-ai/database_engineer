**Dica 1: onde olhar.** A visão `pg_replication_slots` mostra cada slot, se ele está em uso
(`active`) e desde onde o WAL está guardado (`restart_lsn`). Compare com
`pg_current_wal_lsn()` usando `pg_wal_lsn_diff`.
