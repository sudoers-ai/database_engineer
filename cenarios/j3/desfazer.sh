# j3: apaga o slot do chamado e devolve o limite de antes
precisa_primario
q primario "SELECT pg_drop_replication_slot(slot_name) FROM pg_replication_slots WHERE slot_name = 'bi_relatorios' AND NOT active" >/dev/null
devolver_parametro max_slot_wal_keep_size || exit 1
q primario "DROP TABLE IF EXISTS chamados.lote_bi" >/dev/null
marca_apagar
