#!/usr/bin/env bash
# ==========================================================================
# O que os scripts de cada chamado (abrir.sh, desfazer.sh, conferir.sh) usam.
# Carregado por scripts/cenario.sh, depois do scripts/comum.sh.
# ==========================================================================
ESTADO=.cenarios
FALHAS=""

passou() { echo -e "  ${V}✅${F} $*"; }
falhou() { echo -e "  ${R}❌${F} $*"; [ -n "$FALHAS" ] || FALHAS="$*"; }
recusa() { echo; echo -e "${R}❌ $*${F}"; exit 1; }          # falta um pré-requisito

# ----------------------------------------------------------------- consultas
PGQ="-c lock_timeout=5s -c client_min_messages=warning"
# uma consulta num nó (devolve só o valor)
q() { docker exec -i -e PGOPTIONS="$PGQ" "dbe_$1" psql -X -q -At -v ON_ERROR_STOP=1 -U sudoers -d liga_sudoers -c "$2" 2>/dev/null; }
# vários comandos lidos da entrada, numa sessão só
q_sessao() { docker exec -i -e PGOPTIONS="$PGQ" "dbe_$1" psql -X -q -At -v ON_ERROR_STOP=1 -U sudoers -d liga_sudoers 2>&1; }
no() { docker exec -u postgres "dbe_$1" bash -c "$2"; }        # um comando dentro do nó
# o mesmo, para um comando escrito pelo aluno: se em 20 s não terminar, devolve 124.
# O limite corre aqui fora (o Mac não tem o timeout) e o processo NÃO é morto dentro
# do nó: um órfão morto por sinal chega ao postmaster, e o PostgreSQL reinicia tudo
no_prazo() {
  local p fim=$(( SECONDS + 20 ))
  docker exec -u postgres "dbe_$1" bash -c "$2" &
  p=$!
  while kill -0 "$p" 2>/dev/null; do
    if [ "$SECONDS" -ge "$fim" ]; then kill -9 "$p"; wait "$p" 2>/dev/null; return 124; fi
    sleep 0.2
  done
  wait "$p"
}

precisa_no_ar() {
  local n
  for n in "$@"; do
    no_ar "$n" || recusa "O nó $n não está aceitando conexões. Rode: make subir   (e veja: make status)"
  done
}
# o primario precisa ser o primário (e não uma réplica)
precisa_primario() {
  precisa_no_ar primario
  [ "$(q primario "SELECT NOT pg_is_in_recovery()")" = t ] \
    || recusa "O nó primario não é o primário agora (veja make status). Os chamados partem de um primario primário."
}
replica_ligada() {   # a réplica $1 recebe o WAL do primario, pelo slot dela
  no_ar "$1" || return 1
  [ "$(q "$1" "SELECT pg_is_in_recovery() AND EXISTS (SELECT 1 FROM pg_stat_wal_receiver WHERE status = 'streaming' AND sender_host = 'primario')")" = t ] || return 1
  [ "$(q primario "SELECT count(*) FROM pg_replication_slots WHERE slot_name = '$1' AND active")" = 1 ]
}
precisa_replicas() {
  local r
  precisa_primario
  for r in replica1 replica2; do
    replica_ligada "$r" || recusa "Este chamado vem depois da etapa 5: as duas réplicas lendo do primario. Confira com: make conferir e=5   (roteiro: etapas/05_replicacao_assincrona/README.md)"
  done
}
precisa_arquivamento() {
  precisa_primario
  [ "$(q primario "SELECT current_setting('archive_mode') = 'on'")" = t ] \
    || recusa "Este chamado vem depois da etapa 4: o arquivamento do WAL ligado. Confira com: make conferir e=4"
  ate 20 arquivo_em_dia || recusa "O arquivamento do WAL já está falhando antes do chamado: resolva primeiro (make logs n=primario; docs/faq.md)."
}
arquivo_em_dia() {   # arquivamento sem falha pendente
  [ "$(q primario "SELECT last_failed_time IS NULL OR last_archived_time > last_failed_time FROM pg_stat_archiver")" = t ]
}
ate() {   # ate <segundos> <comando...>: repete até o comando dar certo
  local fim=$(( $(date +%s) + $1 )); shift
  until "$@"; do
    [ "$(date +%s)" -ge "$fim" ] && return 1
    sleep 1
  done
}
# as réplicas já aplicaram tudo o que o primario escreveu até agora
replicas_em_dia() {
  local lsn r
  lsn=$(q primario "SELECT pg_current_wal_lsn()")
  for r in replica1 replica2; do
    [ "$(q "$r" "SELECT pg_last_wal_replay_lsn() >= '$lsn'::pg_lsn")" = t ] || return 1
  done
}
# refaz a réplica $1 do zero, como a seção 5.2
refazer_replica() {
  local r="$1"
  bash scripts/zerar.sh "$r" >/dev/null || return 1
  ate 30 slot_solto "$r" || return 1
  q primario "SELECT pg_drop_replication_slot('$r') FROM pg_replication_slots WHERE slot_name = '$r'" >/dev/null
  no "$r" "pg_basebackup -h primario -U replicador -D \$PGDATA -d 'application_name=$r' -R -Xs -C -S $r" || return 1
  docker restart "dbe_$r" >/dev/null || return 1
  bash scripts/esperar.sh "$r" >/dev/null || return 1
  ate 30 replica_ligada "$r"
}
slot_solto() { [ "$(q primario "SELECT count(*) FROM pg_replication_slots WHERE slot_name = '$1' AND active")" = 0 ]; }

# ------------------------------------------------------- estado do chamado
guardar() { printf '%s=%s\n' "$1" "$2" >> "$ESTADO/$CHAMADO.dados"; }
ler()     { sed -n "s/^$1=//p" "$ESTADO/$CHAMADO.dados" 2>/dev/null | tail -1; }
tem_dado() { grep -q "^$1=" "$ESTADO/$CHAMADO.dados" 2>/dev/null; }

# Marca o banco: a conferência só vale no mesmo ambiente em que o chamado foi
# aberto. A partir daqui o chamado conta como aberto (make cenario c=0 desfaz).
marca_criar() {
  local token
  token="$(date +%s)-$RANDOM$RANDOM"
  date +%Y-%m-%dT%H:%M:%S > "$ESTADO/$CHAMADO.aberto"
  guardar token "$token"
  q primario "CREATE SCHEMA IF NOT EXISTS chamados;
    CREATE TABLE IF NOT EXISTS chamados.marca (chamado text PRIMARY KEY, token text NOT NULL);
    INSERT INTO chamados.marca VALUES ('$CHAMADO', '$token')
    ON CONFLICT (chamado) DO UPDATE SET token = excluded.token" >/dev/null || recusa "Não consegui preparar o banco do chamado."
}
marca_confere() {
  [ "$(q primario "SELECT token FROM chamados.marca WHERE chamado = '$CHAMADO'")" = "$(ler token)" ] \
    || recusa "O banco não é mais o mesmo de quando o chamado abriu. Abra de novo: make cenario c=$CHAMADO"
}
marca_apagar() { q primario "DELETE FROM chamados.marca WHERE chamado = '$CHAMADO'" >/dev/null || true; }
limpar_schema() {   # apaga o schema chamados quando não sobrou nada nele
  [ "$(q primario "SELECT count(*) FROM chamados.marca" 2>/dev/null)" = 0 ] || return 0
  q primario "DROP TABLE chamados.marca; DROP SCHEMA chamados" >/dev/null 2>&1 || true
}

# o servidor não pode ter sido reiniciado no meio do chamado
subida_de() { q "$1" "SELECT extract(epoch FROM pg_postmaster_start_time())"; }

# Parâmetro do primario: guarda o valor e se ele estava no ALTER SYSTEM, para
# o desfazer devolver exatamente como era.
guardar_parametro() {
  guardar "valor_$1" "$(q primario "SHOW $1")"
  guardar "alter_$1" "$(q primario "SELECT count(*) FROM pg_file_settings WHERE name = '$1' AND sourcefile LIKE '%postgresql.auto.conf'")"
}
devolver_parametro() {
  tem_dado "valor_$1" || return 0
  if [ "$(ler "alter_$1")" = 0 ]; then
    q primario "ALTER SYSTEM RESET $1" >/dev/null || return 1
  else
    local v; v=$(ler "valor_$1")
    q primario "ALTER SYSTEM SET $1 = '${v//\'/\'\'}'" >/dev/null || return 1
  fi
  q primario "SELECT pg_reload_conf()" >/dev/null
  sleep 1
}

# -------------------------------------------- sessões que ficam abertas no nó
# sessao <nome_da_aplicação> <SQL>: roda em segundo plano dentro do primario
sessao() {
  docker exec -d -e PGAPPNAME="$1" dbe_primario psql -X -q -U sudoers -d liga_sudoers -c "$2"
}
# sessao_parada <nome> <SQL>: roda o SQL e fica "idle in transaction", como um
# programa esquecido aberto (o sleep segura a entrada do psql)
sessao_parada() {
  docker exec -d -e PGAPPNAME="$1" -e SQL="$2" dbe_primario bash -c \
    '{ echo "$SQL"; exec sleep 86401; } | psql -X -q -U sudoers -d liga_sudoers'
}
matar_sessoes() {   # matar_sessoes nome...: encerra no banco e solta o sleep
  local a
  for a in "$@"; do
    q primario "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE application_name = '$a'" >/dev/null
  done
  docker exec dbe_primario bash -c \
    'for p in /proc/[0-9]*; do [ "$(tr "\0" " " < $p/cmdline 2>/dev/null)" = "sleep 86401 " ] && kill ${p#/proc/}; done; true' >/dev/null 2>&1
}
