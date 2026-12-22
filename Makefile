# ==========================================================================
# Liga Sudoers - Database Engineering - atalhos
#
#   make ajuda      lista tudo
#
# Nada aqui e obrigatorio: todo `make` corresponde a um comando `docker`
# que esta escrito em docs/comandos.md. O Makefile so poupa digitacao.
#
# Os nos do cluster:  primario  replica1  replica2  restauracao  logico
#
# Dois atalhos acompanham a trilha inteira:
#   make status          o retrato do cluster e onde eu parei (resumo das etapas)
#   make conferir e=N    fiz certo?  (uma etapa, item por item)
# ==========================================================================
.DEFAULT_GOAL := ajuda
SHELL := /bin/bash
DC    := docker compose
n     ?= primario
t     ?= 30
r     ?= 100
# c= e o chamado (make cenario c=j1); na carga, o numero de clientes e conexoes=
c     ?=
conexoes ?= 4

# Cria o .env na primeira vez (so para voce poder trocar uma porta ocupada).
$(shell [ -f .env ] || cp .env.example .env 2>/dev/null)

.PHONY: ajuda verificar subir status derruba limpar logs consertar diagnostico \
        psql bash bash-desligado sql reiniciar parar ligar zerar carga \
        conferir gabarito gabarito-replicas instalar cenario dica cenarios \
        testar-trilha testar-cenarios testar-docs testar-sem-solucao testar-com-solucao

ajuda:  ## mostra esta ajuda
	@echo ""
	@echo "  Liga Sudoers - Database Engineering"
	@echo "  ---------------------------------------------------------------"
	@grep -E '^[a-zA-Z0-9_-]+:.*?## .*$$' $(MAKEFILE_LIST) \
	  | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[1m%-20s\033[0m %s\n", $$1, $$2}'
	@echo ""
	@echo "  n=<no> escolhe o no: primario (padrao), replica1, replica2, restauracao, logico"
	@echo ""
	@echo "  Etapas do make conferir: 0 ambiente, 1 primario, 2 backup logico, 3 backup fisico,"
	@echo "  4 PITR, 5 replicas, 6 sincrona, 7 failover, 8 logica, 9 particionamento"
	@echo "  Contam as etapas 1 a 9. A 0 e a base, e os desafios sao extra."
	@echo "  Chamados: j1 j2 j3 (Junior), p1 p2 p3 (Pleno), s1 s2 s3 (Senior)"
	@echo ""

# ---------------------------------------------------------------- ambiente
verificar:   ## confere Docker, portas e memoria ANTES de subir
	@bash scripts/verificar.sh

instalar:    ## baixa as imagens do PostgreSQL (o make subir tambem baixa, na primeira vez)
	$(DC) pull

subir:       ## sobe o cluster e espera o primario ficar pronto
	$(DC) up -d
	@bash scripts/esperar.sh primario logico
	@echo ""
	@echo "  Tudo no ar."
	@echo "  Primeira vez? Continue em etapas/01_primario/README.md"
	@echo "  Voltando?     make status mostra onde voce parou"
	@echo ""

status:      ## o retrato do cluster (no, papel, timeline, LSN) e onde voce parou na trilha
	@bash scripts/status.sh

derruba:     ## para os containers (MANTEM os dados)
	$(DC) down

limpar:      ## para tudo e APAGA os dados de todos os nos (recomeca do zero)
	@SIM=$(SIM) bash scripts/limpar.sh

logs:        ## segue o log de um no (make logs n=replica1)
	$(DC) logs -f --tail 50 $(n)

consertar:   ## recria os containers (NAO apaga os dados)
	$(DC) up -d --force-recreate
	@bash scripts/esperar.sh primario logico

diagnostico: ## junta tudo que o instrutor precisa para te ajudar
	@bash scripts/diagnostico.sh

# ------------------------------------------------------------------- nos
psql:        ## abre o psql em um no (make psql n=replica1) - saia com \q
	@bash scripts/psql.sh $(n)

bash:        ## abre um terminal DENTRO do no, como usuario postgres (saia com exit)
	@docker exec -it -u postgres dbe_$(n) bash

bash-desligado: ## terminal com a pasta de dados de um no DESLIGADO (para pg_rewind)
	@bash scripts/desligado.sh $(n)

sql:         ## roda um arquivo .sql em um no (make sql n=primario f=entregas/x.sql)
	@test -n "$(f)" || (echo "uso: make sql n=primario f=caminho/do/arquivo.sql" && exit 1)
	@docker exec -i dbe_$(n) psql -v ON_ERROR_STOP=1 -U sudoers -d liga_sudoers -f /repo/$(f)

reiniciar:   ## reinicia um no e espera ele aceitar conexoes (make reiniciar n=replica1)
	docker restart dbe_$(n)
	@bash scripts/esperar.sh $(n)

parar:       ## desliga um no de forma limpa (make parar n=replica1)
	docker stop dbe_$(n)

ligar:       ## liga um no que foi desligado (make ligar n=replica1)
	docker start dbe_$(n)
	@bash scripts/esperar.sh $(n)

zerar:       ## APAGA a pasta de dados de um no vazio (replica1, replica2, restauracao)
	@bash scripts/zerar.sh $(n)

carga:       ## simula vendas (make carga t=30 r=100 n=primario; r=0 = sem limite)
	@echo "Simulando vendas em $(n) por $(t)s, $(if $(filter-out 0,$(r)),$(r) vendas/s,sem limite de vendas/s)..."
	@set -o pipefail; docker exec dbe_$(n) pgbench -n -U sudoers -d liga_sudoers -T $(t) -c $(conexoes) -P 5 $(if $(filter-out 0,$(r)),-R $(r)) \
	  -f /repo/carga/vendas.sql 2>&1 | grep -E "^progress|^number of transactions actually|^tps|^latency average|^pgbench: error|ERROR"

# ------------------------------------------------------------- conferencia
conferir:    ## fiz certo? uma etapa (make conferir e=5) ou um chamado (make conferir c=j1)
	@if [ -n "$(c)" ]; then bash scripts/cenario.sh conferir "$(c)"; else bash scripts/conferir.sh $(e); fi

gabarito:    ## o gabarito publico: so a etapa 5 tem (make gabarito e=5)
	@if [ "$(e)" = 5 ]; then bash scripts/gabarito_replicas.sh; else \
	  echo "So a etapa 5 tem atalho (make gabarito e=5, o mesmo que make gabarito-replicas)."; \
	  echo "Nas outras, o roteiro da etapa e o passo a passo."; exit 1; fi

gabarito-replicas: ## ATALHO: cria replica1 e replica2 (a etapa 5 pronta)
	@bash scripts/gabarito_replicas.sh

# ---------------------------------------------------------- chamados do dia a dia
cenario:     ## abre um chamado do dia a dia (make cenario c=j1); c=0 desfaz o aberto
	@test -n "$(c)" || (echo "uso: make cenario c=j1   (c=0 desfaz o aberto; a lista: make cenarios)" && exit 1)
	@bash scripts/cenario.sh abrir "$(c)"

dica:        ## a proxima dica de um chamado (make dica c=j1)
	@test -n "$(c)" || (echo "uso: make dica c=j1" && exit 1)
	@bash scripts/cenario.sh dica "$(c)"

cenarios:    ## os chamados do dia a dia: abertos, resolvidos e as dicas vistas
	@bash scripts/cenario.sh listar

# -------------------------------------------------------------- manutencao
testar-trilha: ## (manutencao) do zero: nenhuma etapa passa sem nada feito e a trilha inteira passa (SIM=1)
	@SIM='$(SIM)' bash scripts/testar_trilha.sh

testar-cenarios: ## (manutencao) abre, reprova e desfaz cada chamado; s=PASTA testa as solucoes (SIM=1)
	@SIM='$(SIM)' bash scripts/testar_cenarios.sh $(s)

testar-docs: ## (manutencao) coerencia da documentacao, dos chamados e das imagens (sem banco)
	@python3 tests/conferir_docs.py

testar-sem-solucao: ## (prova publica) trilha do zero, chamados sem solucao e documentacao (SIM=1)
	@SIM='$(SIM)' bash scripts/testar_trilha.sh
	@SIM='$(SIM)' bash scripts/testar_cenarios.sh
	@python3 tests/conferir_docs.py

testar-com-solucao: ## (prova privada) trilha do zero e as solucoes dos chamados (SOLUCOES=<pasta> SIM=1)
	@test -n "$(SOLUCOES)" && test -d "$(SOLUCOES)" || { echo "uso: make testar-com-solucao SOLUCOES=<pasta das solucoes>"; exit 1; }
	@SIM='$(SIM)' bash scripts/testar_trilha.sh
	@SIM='$(SIM)' bash scripts/testar_cenarios.sh "$(SOLUCOES)"
