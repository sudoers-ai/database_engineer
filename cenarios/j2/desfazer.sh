# j2: apaga a tabela e o backup do chamado (bancos de cópia que você criou ficam)
precisa_primario
q primario "DROP TABLE IF EXISTS chamados.cupons" >/dev/null || exit 1
no primario "rm -rf /backup/chamados/j2"
marca_apagar
