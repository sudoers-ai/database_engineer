# s1: apaga os contratos e o backup do chamado (o restauracao fica como você deixou)
precisa_primario
q primario "DROP TABLE IF EXISTS chamados.contratos" >/dev/null || exit 1
no primario "rm -rf /backup/chamados/s1"
marca_apagar
