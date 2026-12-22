**Dica 2: o que está errado.** Há um slot que ninguém está lendo. O servidor guarda todo o
WAL desde a última posição dele, para sempre. Os slots das réplicas estão em uso. Falta também
o limite: veja o parâmetro `max_slot_wal_keep_size`.
