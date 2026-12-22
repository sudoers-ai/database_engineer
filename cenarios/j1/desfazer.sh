# j1: encerra as três sessões e apaga as tabelas
precisa_primario
matar_sessoes planilha_precos reajuste_precos relatorio_diretoria
q primario "DROP TABLE IF EXISTS chamados.tabela_precos, chamados.precos_antes, chamados.reajustes" >/dev/null || exit 1
marca_apagar
