# j1: o reajuste entrou uma vez, só o bloqueador saiu, sem reiniciar
if [ "$(subida_de primario)" = "$(ler subida)" ]; then passou "o servidor não foi reiniciado"
else falhou "o servidor foi reiniciado: em produção isso derrubaria a loja inteira (abra o chamado de novo)"; fi
if [ "$(q primario "SELECT count(*) FROM pg_stat_activity WHERE application_name = 'reajuste_precos' AND wait_event_type = 'Lock'")" != 0 ]; then
  falhou "o reajuste ainda está esperando: quem segura as linhas continua lá"
fi
r=$(q primario "SELECT (SELECT count(*) FROM chamados.reajustes) || ' ' ||
  (SELECT count(*) FROM chamados.precos_antes a JOIN chamados.tabela_precos t USING (id_produto)
    WHERE t.preco IS DISTINCT FROM CASE WHEN a.id_produto <= 50 THEN round(a.preco * 1.05, 2) ELSE a.preco END)")
if [ "$r" = "1 0" ]; then passou "o reajuste de 5% entrou, uma única vez"
else falhou "o reajuste não entrou como deveria: ${r%% *} registro(s) e ${r##* } preço(s) diferente(s) do esperado"; fi
if [ "$(q primario "SELECT count(*) FROM pg_stat_activity WHERE pid = $(ler pid_relatorio) AND application_name = 'relatorio_diretoria'")" = 1 ]; then
  passou "o relatório da diretoria continua rodando"
else
  falhou "o relatório da diretoria foi derrubado: encerre só quem bloqueia (abra o chamado de novo)"
fi
