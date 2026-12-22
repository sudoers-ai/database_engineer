#!/usr/bin/env bash
# ==========================================================================
# As conferencias de cada etapa da trilha. Este arquivo nao e executado
# sozinho: ele e carregado por
#
#   scripts/conferir.sh   make conferir e=N   o detalhe de UMA etapa
#   scripts/status.sh     make status         o resumo de todas
#
# Os dois usam as MESMAS conferencias, entao nunca discordam.
#
# Tudo aqui so LE o cluster: nada e criado, apagado ou alterado.
#
# Como cada etapa e escrita:
#   rotulos "a" "b"    os grupos da etapa, na ordem em que aparecem no resumo
#   item  "a"          as conferencias seguintes sao PROVA de trabalho feito:
#                      so passam se o aluno fez aquele trecho do roteiro
#   fecho "b"          as seguintes tambem sao verdade num cluster em que
#                      ninguem mexeu (ex.: "banco de copia removido"). Elas
#                      so contam no resumo depois que a etapa comecou
#   passou / falhou    o resultado de uma conferencia
#   lembrete           um aviso que nao impede de seguir
#   comecou            ha rastro de que o aluno comecou a etapa
# ==========================================================================

MODO="${MODO:-detalhe}"      # detalhe = imprime cada linha | resumo = so registra
falhas=0; avisos=0
COMECOU=0                    # o aluno ja comecou esta etapa?
FORA=""                      # nos desligados de que a etapa precisava
MEIO=0                       # etapa 7: no meio do roteiro (no desligado faz parte)
NO_BACKUP=""                 # um no ligado, para olhar o storage de backup
ITEM=""; TIPO=prova
ROTULOS=(); RES=()

# numero | nome curto (resumo) | titulo | roteiro
ETAPAS=(
  "0|ambiente|Ambiente|README.md"
  "1|primário|Conhecer o primário|etapas/01_primario/README.md"
  "2|backup lógico|Backup lógico|etapas/02_backup_logico/README.md"
  "3|backup físico|Backup físico|etapas/03_backup_fisico/README.md"
  "4|PITR|PITR|etapas/04_pitr/README.md"
  "5|réplicas|Replicação assíncrona|etapas/05_replicacao_assincrona/README.md"
  "6|síncrona|Replicação síncrona|etapas/06_replicacao_sincrona/README.md"
  "7|failover|Failover e switchover|etapas/07_failover/README.md"
  "8|lógica|Replicação lógica|etapas/08_replicacao_logica/README.md"
  "9|particionamento|Particionamento|etapas/09_particionamento/README.md"
)
DESAFIOS="desafios/desafios.md"
campo() { echo "${ETAPAS[$1]}" | cut -d'|' -f"$2"; }     # campo 5 3 -> titulo da etapa 5
nome_de()    { campo "$1" 2; }
titulo_de()  { campo "$1" 3; }
roteiro_de() { [ "$1" -le 9 ] && campo "$1" 4 || echo "$DESAFIOS"; }

rotulos()  { ROTULOS=("$@"); }
item()     { ITEM="$1"; TIPO=prova; }
fecho()    { ITEM="$1"; TIPO=fecho; }
comecou()  { COMECOU=1; }
passou()   { [ "$MODO" = detalhe ] && ok "$*"; RES+=("$ITEM|t"); [ "$TIPO" = prova ] && COMECOU=1; return 0; }
falhou()   { [ "$MODO" = detalhe ] && erro "$*"; falhas=$((falhas + 1)); RES+=("$ITEM|f"); return 0; }
lembrete() { [ "$MODO" = detalhe ] && aviso "$*"; avisos=$((avisos + 1)); return 0; }
nota()     { [ "$MODO" = detalhe ] && echo -e "  ${C}$*${F}"; return 0; }

# checa uma condicao SQL que devolve 't' ou 'f'
sql_v() { [ "$(sql "$1" "$2")" = "t" ]; }

marcar_fora() { case " $FORA " in *" $1 "*) ;; *) FORA="$FORA $1" ;; esac; }

# O arquivo (ou pasta) existe no storage de backup? Todos os nos montam o
# mesmo /backup, entao qualquer no LIGADO serve para olhar (o primario pode
# estar desligado, como no meio da etapa 7).
existe() {
  local n
  if [ -z "$NO_BACKUP" ]; then
    NO_BACKUP=-
    for n in "${NOS[@]}"; do
      if [ "$(container "$n")" = running ]; then NO_BACKUP=$n; break; fi
    done
  fi
  if [ "$NO_BACKUP" = - ]; then marcar_fora primario; return 1; fi
  docker exec "dbe_$NO_BACKUP" test -e "$1" 2>/dev/null
}

# Os nos pedidos aceitam conexoes? Se algum nao aceita, diz o motivo e o que
# fazer. DICA (opcional) e a secao do roteiro que enche um no vazio:
#     DICA="seção 3.7" precisa_no_ar primario restauracao
precisa_no_ar() {
  local n estado
  for n in "$@"; do
    no_ar "$n" && continue
    estado=$(container "$n")
    # desligado e diferente de "ligado, esperando dados": so o primeiro caso
    # impede o resumo (make status) de olhar a etapa
    if [ "$estado" = ausente ]; then
      marcar_fora "$n"; falhou "o nó $n não foi criado (make subir)"
    elif [ "$estado" != running ]; then
      marcar_fora "$n"; falhou "o nó $n está desligado (make ligar n=$n)"
    elif ! tem_dados "$n"; then
      falhou "o nó $n ainda está vazio, esperando dados${DICA:+ ($DICA)}"
    else
      falhou "o PostgreSQL do nó $n não está aceitando conexões agora (o motivo: make logs n=$n)"
    fi
    return 1
  done
}

# a replica recebe WAL de $2, por streaming?
replica_de() {
  local r="$1" origem="$2"
  sql_v "$r" "SELECT pg_is_in_recovery() AND EXISTS (SELECT 1 FROM pg_stat_wal_receiver WHERE status = 'streaming' AND sender_host = '$origem')"
}

titulo() {
  [ "$MODO" = detalhe ] || return 0
  echo
  echo -e "${N}Conferindo a etapa $e - $1${F}"
  echo
}

# ------------------------------------------------------------------ etapa 0
etapa_0() {
  titulo "Ambiente"
  rotulos "containers" "primario" "logico" "nós vazios" "storage de backup"
  local n estado ligados=0 v pes pro ped desc=""

  item "containers"
  for n in "${NOS[@]}"; do
    estado=$(container "$n")
    case "$estado" in
      running) ligados=$((ligados + 1)) ;;
      ausente) falhou "o container do nó $n não foi criado (passo 4 do README: make subir)" ;;
      *)       falhou "o nó $n está desligado (make ligar n=$n; se você está no meio da etapa 7, é o roteiro que manda desligar)" ;;
    esac
  done
  [ "$ligados" = "${#NOS[@]}" ] && passou "os 5 containers estão criados e ligados: ${NOS[*]}"

  item "primario"
  if [ "$(container primario)" = running ]; then
    if no_ar primario; then
      v=$(sql primario "SELECT current_setting('server_version_num')::int / 10000")
      pes=$(sql primario "SELECT count(*) FROM pessoas"); pro=$(sql primario "SELECT count(*) FROM produtos")
      ped=$(sql primario "SELECT count(*) FROM pedidos")
      # (pelo maior id, e nao pela contagem: a etapa 9 arquiva o mes mais antigo)
      if [ "$(sql primario "SELECT max(id) >= 100000 FROM pedidos")" = t ]; then
        passou "primario (PostgreSQL $v) aceita conexões, com a loja carregada: $pes pessoas, $pro produtos, $ped pedidos"
      else
        falhou "primario aceita conexões, mas a loja não está carregada (pedidos: ${ped:-nenhum}). Veja docs/faq.md, seção Recomeçando"
      fi
    else
      falhou "o PostgreSQL do primario ainda não aceita conexões: espere alguns segundos e confira de novo (o motivo, se demorar: make logs n=primario)"
    fi
  fi

  item "logico"
  if [ "$(container logico)" = running ]; then
    if no_ar logico; then
      passou "logico (PostgreSQL $(sql logico "SELECT current_setting('server_version_num')::int / 10000")) aceita conexões"
    else
      falhou "o PostgreSQL do logico ainda não aceita conexões: espere alguns segundos e confira de novo (make logs n=logico)"
    fi
  fi

  item "nós vazios"
  for n in replica1 replica2 restauracao; do
    [ "$(container "$n")" = running ] || continue
    if ! tem_dados "$n"; then desc="$desc${desc:+, }$n esperando dados"
    elif no_ar "$n"; then     desc="$desc${desc:+, }$n no ar"
    else lembrete "$n tem dados, mas o PostgreSQL dele não aceita conexões agora (make logs n=$n)"; fi
  done
  [ -n "$desc" ] && passou "$desc"
  case "$desc" in *"esperando dados"*)
    nota "     \"esperando dados\" não é erro: esses nós nascem vazios e você os enche nas etapas 3, 4 e 5." ;;
  esac

  item "storage de backup"
  if [ "$(container primario)" = running ]; then
    if docker exec dbe_primario test -d /backup 2>/dev/null; then passou "storage de backup montado em /backup"
    else falhou "o primario não enxerga a pasta /backup (make consertar)"; fi
  fi
}

# ------------------------------------------------------------------ etapa 1
# A replica foi clonada? Olha os dados do no, ligado ou desligado (o roteiro
# manda desligar replicas depois da etapa 5): o docker cp le um container parado
clonada() { docker cp "dbe_$1:$(pasta_dados "$1")/PG_VERSION" - >/dev/null 2>&1; }

etapa_1() {
  titulo "Conhecer o primário"
  rotulos "experimento do WAL" "queda de energia" "um dia de vendas"
  local n ped r apagada=nao ausentes=""

  item "experimento do WAL"
  if precisa_no_ar primario; then
    # a secao 5.7 apaga a teste_wal de proposito, para mostrar que o DROP
    # tambem replica: depois dela, o rastro da etapa 1 deixa de existir. So
    # pode ter sido ela quem apagou com a etapa 5 feita: o usuario replicador
    # (5.1) e as duas replicas clonadas (5.2 e 5.4). O usuario sozinho nao
    # prova nada, e sem isso vale o que a etapa 1 pede
    if sql_v primario "SELECT to_regclass('teste_wal') IS NULL AND EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'replicador')"; then
      apagada=sim
      for r in replica1 replica2; do
        if [ "$(container "$r")" = ausente ]; then ausentes="$ausentes $r"
        elif ! clonada "$r"; then apagada=nao; fi
      done
    fi
    if [ "$apagada" = sim ] && [ -n "$ausentes" ]; then
      # sem o container, nao ha o que olhar
      for r in $ausentes; do
        marcar_fora "$r"; falhou "o nó $r não foi criado (make subir)"
      done
    elif [ "$apagada" = sim ]; then
      comecou
      fecho "experimento do WAL"
      passou "a tabela teste_wal foi apagada na etapa 5 (seção 5.7, de propósito): o experimento da etapa 1 ficou para trás"
      RES+=("queda de energia|t")
    else
      n=$(sql primario "SELECT count(*) FROM teste_wal")
      if [ "${n:-0}" -ge 1 ] 2>/dev/null; then
        passou "tabela teste_wal criada, com $n linhas: você viu o LSN andar (seção 1.4)"
      else
        falhou "a tabela teste_wal não existe ou está vazia (seção 1.4: CREATE TABLE teste_wal e o INSERT)"
      fi

      item "queda de energia"
      if sql_v primario "SELECT EXISTS (SELECT 1 FROM teste_wal WHERE texto = 'gravada um instante antes da queda')"; then
        passou "a linha gravada um instante antes da queda está no banco: o WAL refez (seção 1.5)"
      else
        falhou "falta a linha 'gravada um instante antes da queda' em teste_wal (seção 1.5: o INSERT, o docker kill e o make ligar)"
      fi
    fi

    # (fecho: o make carga tambem e usado nas etapas seguintes)
    fecho "um dia de vendas"
    # (pelo maior id, e nao pela contagem: a etapa 9 arquiva o mes mais antigo)
    ped=$(sql primario "SELECT max(id) FROM pedidos")
    if [ "${ped:-0}" -gt 100000 ] 2>/dev/null; then
      passou "a loja vendeu: $((ped - 100000)) pedidos além dos 100 mil do histórico (seção 1.6)"
    else
      falhou "nenhum pedido além dos 100 mil do histórico (seção 1.6: make carga t=20)"
    fi
  fi
  if [ "$MODO" = detalhe ]; then
    echo
    nota "O resto desta etapa é observação: a prova é saber responder às perguntas da lista"
    nota "\"✔️ Confira\", no fim do roteiro, e preencher o diagnóstico da seção 1.7."
  fi
}

# ------------------------------------------------------------------ etapa 2
etapa_2() {
  titulo "Backup lógico"
  rotulos "dumps (3 formatos)" "usuários" "tabela restaurada" "cópia removida"
  local f rotulo pk fk tg fks
  for f in liga_sudoers.sql liga_sudoers.dump liga_sudoers_dir globais.sql; do
    case "$f" in
      *.sql) [ "$f" = globais.sql ] && rotulo="usuários e senhas" || rotulo="dump em formato texto" ;;
      *.dump) rotulo="dump em formato custom" ;;
      *) rotulo="dump em formato diretório" ;;
    esac
    [ "$f" = globais.sql ] && item "usuários" || item "dumps (3 formatos)"
    if existe "/backup/dumps/$f"; then passou "$rotulo: /backup/dumps/$f"
    else falhou "$rotulo: falta /backup/dumps/$f (seção 2.1 / 2.3)"; fi
  done
  item "tabela restaurada"
  if precisa_no_ar primario; then
    if ! sql_v primario "SELECT to_regclass('itens_pedidos') IS NOT NULL"; then
      comecou      # a tabela so some no incidente da secao 2.5
      falhou "a tabela itens_pedidos não existe: restaure-a (seção 2.6)"
    elif ! sql_v primario "SELECT 'itens_pedidos'::regclass::oid > 'auditoria_pedidos'::regclass::oid"; then
      # No banco original a itens_pedidos foi criada ANTES da auditoria_pedidos
      # (o oid dela e menor). Depois do DROP e da restauracao ela e uma tabela
      # nova, com oid maior. Se ainda e menor, o incidente nao aconteceu.
      falhou "itens_pedidos ainda é a tabela original: o incidente e a restauração não foram feitos (seções 2.5 e 2.6)"
    else
      pk=$(sql primario "SELECT count(*) FROM pg_constraint WHERE conrelid = 'itens_pedidos'::regclass AND contype = 'p'")
      fk=$(sql primario "SELECT count(*) FROM pg_constraint WHERE conrelid = 'itens_pedidos'::regclass AND contype = 'f'")
      tg=$(sql primario "SELECT count(*) FROM pg_trigger WHERE tgrelid = 'itens_pedidos'::regclass AND NOT tgisinternal")
      if [ "$pk" = 1 ] && [ "$tg" = 1 ] && [ "$fk" -ge 1 ]; then
        [ "$fk" = 1 ] && fks="1 chave estrangeira" || fks="$fk chaves estrangeiras"
        passou "itens_pedidos restaurada com chave primária, trigger e $fks"
      else
        falhou "itens_pedidos voltou incompleta (PK: $pk, trigger: $tg, FKs: $fk). Use pg_restore -L (seção 2.6)"
      fi
    fi
    fecho "cópia removida"
    if sql_v primario "SELECT NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = 'liga_sudoers_copia')"; then
      passou "banco de cópia removido"
    else
      comecou
      falhou "o banco liga_sudoers_copia ainda existe (seção 2.8: dropdb)"
    fi
  fi
}

# ------------------------------------------------------------------ etapa 3
etapa_3() {
  titulo "Backup físico"
  rotulos "backup físico" "backup compactado" "restauração em outro nó"
  local tl3 nr np
  item "backup físico"
  if existe /backup/base/etapa3/backup_label && existe /backup/base/etapa3/backup_manifest; then
    passou "backup físico em /backup/base/etapa3 (com backup_label e backup_manifest)"
  else
    falhou "falta o backup físico em /backup/base/etapa3 (seção 3.2)"
  fi
  item "backup compactado"
  if existe /backup/base/etapa3_tar/base.tar.gz; then
    passou "backup compactado em /backup/base/etapa3_tar"
  else
    falhou "falta o backup compactado em /backup/base/etapa3_tar (seção 3.5)"
  fi
  tl3=$(sql restauracao "SELECT timeline_id FROM pg_control_checkpoint()" || echo "")
  if [ "${tl3:-1}" -ge 2 ] 2>/dev/null; then
    fecho "restauração em outro nó"
    passou "restauracao já foi reaproveitado no PITR da etapa 4 (timeline $tl3): a restauração da etapa 3 ficou para trás"
  else
    item "restauração em outro nó"
    if DICA="seção 3.7" precisa_no_ar primario restauracao; then
      if sql_v restauracao "SELECT NOT pg_is_in_recovery()"; then
        passou "restauracao no ar, restaurado do backup e aceitando escrita"
      else
        falhou "restauracao ainda está em recuperação: ele não terminou de subir como servidor independente (seção 3.7)"
      fi
      nr=$(sql restauracao "SELECT count(*) FROM categorias")
      np=$(sql primario "SELECT count(*) FROM categorias")
      if sql_v primario "SELECT EXISTS (SELECT 1 FROM categorias WHERE descricao = 'Criada depois do backup físico')" \
         && ! sql_v restauracao "SELECT EXISTS (SELECT 1 FROM categorias WHERE descricao = 'Criada depois do backup físico')"; then
        passou "restauracao tem $nr categorias e o primario $np: o backup é de antes da categoria nova"
      else
        falhou "a categoria 'Criada depois do backup físico' deveria existir só no primario (seção 3.6)"
      fi
    fi
  fi
}

# ------------------------------------------------------------------ etapa 4
etapa_4() {
  titulo "PITR"
  rotulos "arquivamento do WAL" "backup base" "volta no tempo" "produção consertada"
  local arq tl sp sr pp pr
  item "arquivamento do WAL"
  if precisa_no_ar primario; then
    if sql_v primario "SELECT current_setting('archive_mode') = 'on'"; then
      arq=$(sql primario "SELECT archived_count FROM pg_stat_archiver")
      if sql_v primario "SELECT last_failed_time IS NULL OR last_archived_time > last_failed_time FROM pg_stat_archiver"; then
        passou "arquivamento ligado e sem falhas ($arq segmentos arquivados)"
      else
        falhou "o arquivamento está FALHANDO: veja pg_stat_archiver e make logs n=primario (seção 4.2 e docs/faq.md)"
      fi
    else
      falhou "archive_mode não está ligado no primario (seção 4.2)"
    fi
  fi
  item "backup base"
  if existe /backup/base/pitr/backup_label; then
    passou "backup base com arquivamento em /backup/base/pitr"
  else
    falhou "falta o backup base em /backup/base/pitr (seção 4.3)"
  fi
  # so vale se o s1 foi mesmo aberto ou resolvido (.cenarios/s1.*) e o no ja
  # passou por uma recuperacao: a tabela sozinha qualquer um cria a mao
  if compgen -G '.cenarios/s1.*' >/dev/null \
     && sql_v restauracao "SELECT to_regclass('chamados.contratos') IS NOT NULL" 2>/dev/null \
     && [ "$(sql restauracao "SELECT timeline_id FROM pg_control_checkpoint()")" -ge 2 ] 2>/dev/null; then
    # o chamado s1 e uma volta no tempo que reaproveita o restauracao: o no ja
    # nao guarda o que a etapa 4 deixou
    fecho "volta no tempo"
    passou "restauracao foi reaproveitado no chamado s1 (também uma volta no tempo): a da etapa 4 ficou para trás"
    fecho "produção consertada"
    passou "o conserto da etapa 4 ficou para trás"
    return 0
  fi
  item "volta no tempo"
  if DICA="seções 3.7 e 4.7" precisa_no_ar primario restauracao; then
    tl=$(sql restauracao "SELECT timeline_id FROM pg_control_checkpoint()")
    if sql_v restauracao "SELECT NOT pg_is_in_recovery()" && [ "${tl:-1}" -ge 2 ] \
       && sql_v restauracao "SELECT count(*) = 0 FROM itens_pedidos WHERE valor_total <= 0.03"; then
      passou "restauracao recuperado até um ponto anterior ao deploy (timeline $tl)"
    else
      falhou "restauracao não foi recuperado até antes do deploy (seção 4.7)"
    fi
    fecho "produção consertada"
    sp=$(sql primario "SELECT sum(valor_unit) FROM produtos")
    sr=$(sql restauracao "SELECT sum(valor_unit) FROM produtos")
    if [ -n "$sp" ] && [ "$sp" = "$sr" ] && sql_v primario "SELECT min(valor_unit) > 0.01 FROM produtos"; then
      passou "preços da produção iguais aos do restauracao (soma $sp)"
    else
      falhou "os preços da produção ($sp) não batem com os do restauracao ($sr) (seção 4.9)"
    fi
    pp=$(sql primario "SELECT count(*) FROM pedidos")
    pr=$(sql restauracao "SELECT count(*) FROM pedidos")
    if [ "${pp:-0}" -gt "${pr:-0}" ]; then
      passou "as vendas de depois do bug continuam na produção ($((pp - pr)) a mais que no restauracao)"
    else
      falhou "a produção deveria ter mais pedidos que o restauracao: o conserto é só nos preços, sem restaurar a produção (seção 4.9)"
    fi
  fi
}

# ------------------------------------------------------------------ etapa 5
etapa_5() {
  titulo "Replicação assíncrona"
  rotulos "replicador" "replica1" "replica2" "slots" "teste de fogo" "réplica não é backup"
  local r np iguais
  item "replicador"
  if precisa_no_ar primario; then
    if sql_v primario "SELECT rolreplication AND NOT rolsuper FROM pg_roles WHERE rolname = 'replicador'"; then
      passou "usuário replicador existe, com REPLICATION e sem superusuário"
    else
      falhou "falta o usuário replicador com REPLICATION (seção 5.1)"
    fi
    if sql_v primario "SELECT EXISTS (SELECT 1 FROM pg_hba_file_rules WHERE 'replication' = ANY(database) AND 'replicador' = ANY(user_name))"; then
      passou "pg_hba.conf libera a replicação para o replicador"
    else
      falhou "falta a linha do replicador no pg_hba.conf (seção 5.1)"
    fi
  fi
  for r in replica1 replica2; do
    item "$r"
    if DICA="seções 5.2 e 5.4" precisa_no_ar "$r"; then
      if replica_de "$r" primario; then
        passou "$r é réplica e está recebendo o WAL do primario (streaming)"
      else
        falhou "$r não está recebendo o WAL do primario (seções 5.2 e 5.4)"
      fi
    fi
  done
  if no_ar primario; then
    item "slots"
    if sql_v primario "SELECT count(*) = 2 FROM pg_replication_slots WHERE slot_name IN ('replica1', 'replica2') AND active"; then
      passou "slots replica1 e replica2 ativos no primario"
    else
      falhou "os slots replica1 e replica2 deveriam existir e estar ativos no primario (seções 5.2 e 5.4: o -C -S do pg_basebackup)"
    fi
    item "teste de fogo"
    np=$(sql primario "SELECT count(*) FROM teste_replicacao" || echo "")
    if [ -n "$np" ]; then
      iguais=1
      for r in replica1 replica2; do
        [ "$(sql "$r" "SELECT count(*) FROM teste_replicacao")" = "$np" ] || iguais=0
      done
      [ "$iguais" = 1 ] && passou "teste_replicacao igual nos três nós ($np linhas)" \
                        || falhou "teste_replicacao diferente entre os nós (seção 5.3; as duas réplicas estão recebendo o WAL?)"
    else
      falhou "a tabela teste_replicacao não existe (seção 5.3)"
    fi
    # (fecho: num cluster em que a etapa 1 nao foi feita a tabela nunca existiu)
    fecho "réplica não é backup"
    if sql_v primario "SELECT to_regclass('teste_wal') IS NULL"; then
      passou "a tabela teste_wal foi apagada, e o DROP chegou às réplicas: réplica não é backup (seção 5.7)"
    else
      falhou "a tabela teste_wal ainda existe: falta o DROP da seção 5.7 (réplica não é backup)"
    fi
  fi
}

# ------------------------------------------------------------------ etapa 6
etapa_6() {
  titulo "Replicação síncrona"
  rotulos "testes síncronos" "linhas nas réplicas" "de volta ao assíncrono"
  local faltam np r iguais
  item "testes síncronos"
  if precisa_no_ar primario; then
    # qualquer linha de teste sincrono ja e rastro da etapa
    sql_v primario "SELECT EXISTS (SELECT 1 FROM teste_replicacao WHERE modo LIKE 'sincrono%' OR modo LIKE '%replay congelado')" && comecou
    faltam=$(sql primario "SELECT count(*) FROM (VALUES ('sincrono FIRST 1'), ('sincrono ANY 1'),
               ('sincrono, nenhuma replica no ar'), ('remote_apply, replay congelado')) v(m)
             WHERE NOT EXISTS (SELECT 1 FROM teste_replicacao t WHERE t.modo = v.m)")
    if [ "$faltam" = 0 ]; then
      passou "teste_replicacao tem as linhas de todos os testes (FIRST, ANY, nenhuma réplica, remote_apply)"
    else
      falhou "faltam ${faltam:-os} testes em teste_replicacao (seções 6.1 a 6.5)"
    fi
    for r in replica1 replica2; do
      [ "$(container "$r")" = running ] || marcar_fora "$r"
    done
    fecho "linhas nas réplicas"
    np=$(sql primario "SELECT count(*) FROM teste_replicacao")
    iguais=1
    [ -n "$np" ] || iguais=0
    for r in replica1 replica2; do
      [ "$(sql "$r" "SELECT count(*) FROM teste_replicacao")" = "$np" ] || iguais=0
    done
    [ "$iguais" = 1 ] && passou "as linhas chegaram às duas réplicas, inclusive a gravada sem réplica no ar" \
                      || falhou "as réplicas não têm as mesmas linhas de teste_replicacao que o primario (make status: as duas estão lendo dele?)"
    fecho "de volta ao assíncrono"
    if sql_v primario "SELECT current_setting('synchronous_standby_names') = ''"; then
      passou "synchronous_standby_names vazio: o cluster voltou ao assíncrono"
    else
      comecou
      falhou "o cluster ainda está síncrono: rode a seção 6.7"
    fi
    if replica_de replica1 primario && replica_de replica2 primario; then
      passou "replica1 e replica2 recebendo o WAL do primario"
    else
      falhou "replica1 e replica2 deveriam estar recebendo o WAL do primario (make status)"
    fi
  fi
}

# ------------------------------------------------------------------ etapa 7
etapa_7() {
  titulo "Failover e switchover"
  rotulos "primario de volta" "cluster refeito" "3 fases" "sem split-brain"
  local n tl ok3 sb fases
  # a tabela teste_failover, em qualquer no que responda, e rastro da etapa
  # (no meio dela o primario pode estar desligado)
  for n in primario replica1 replica2; do
    no_ar "$n" && sql_v "$n" "SELECT to_regclass('teste_failover') IS NOT NULL" && comecou
  done
  # "No meio" da etapa = ela comecou e o primario ainda nao recebeu o posto de
  # volta (a linha do switchover, da secao 7.7). Nesse trecho o roteiro
  # desliga e religa nos de proposito.
  if [ "$COMECOU" = 1 ] && ! { no_ar primario && sql_v primario "SELECT NOT pg_is_in_recovery() AND EXISTS
         (SELECT 1 FROM teste_failover WHERE onde = 'primario, de volta (switchover)')"; }; then
    MEIO=1
  fi
  item "primario de volta"
  if [ "$COMECOU" = 1 ] && [ "$(container primario)" != running ]; then
    # mandar ligar aqui, sem mais, atropelaria o roteiro
    marcar_fora primario
    falhou "o primario está desligado. No meio desta etapa isso faz parte do roteiro (seções 7.2 a 7.5): siga-o até o switchover (seção 7.7) e confira de novo. Fora dela: make ligar n=primario"
  elif DICA="são as réplicas da etapa 5; faltou a ela? etapas/05_replicacao_assincrona/README.md" precisa_no_ar primario replica1 replica2; then
    tl=$(sql primario "SELECT ('x' || substr(pg_walfile_name(pg_current_wal_lsn()), 1, 8))::bit(32)::int" 2>/dev/null)
    if sql_v primario "SELECT NOT pg_is_in_recovery()" && [ "${tl:-0}" -ge 3 ]; then
      passou "primario é o primário, na timeline $tl"
    else
      falhou "o primario deveria ser o primário, na timeline 3 ou maior (seção 7.7)"
    fi
    fecho "cluster refeito"
    if replica_de replica1 primario && replica_de replica2 primario; then
      passou "replica1 e replica2 recebendo o WAL do primario, na timeline $tl"
    else
      falhou "replica1 e replica2 deveriam ler do primario (seção 7.7)"
    fi
    if sql_v primario "SELECT count(*) = 2 FROM pg_replication_slots WHERE slot_name IN ('replica1', 'replica2') AND active"; then
      passou "slots replica1 e replica2 ativos no primario"
    else
      falhou "faltam os slots replica1 e replica2 no primario (seção 7.7)"
    fi
    if ! sql_v primario "SELECT to_regclass('teste_failover') IS NOT NULL"; then
      item "3 fases"
      falhou "a tabela teste_failover não existe: a etapa ainda não foi começada (seção 7.1)"
    else
      ok3=1; sb=0
      for n in primario replica1 replica2; do
        fases=$(sql "$n" "SELECT count(DISTINCT onde) FROM teste_failover WHERE onde IN
                 ('primario, antes da queda', 'replica1, novo primario', 'primario, de volta (switchover)')")
        [ "$fases" = 3 ] || ok3=0
        [ "$(sql "$n" "SELECT count(*) FROM teste_failover WHERE onde LIKE '%split-brain%'")" = 0 ] || sb=1
      done
      item "3 fases"
      [ "$ok3" = 1 ] && passou "teste_failover tem as 3 fases (antes da queda, failover, switchover) nos três nós" \
                     || falhou "teste_failover deveria ter as 3 fases nos três nós (seções 7.1, 7.3 e 7.7)"
      fecho "sem split-brain"
      [ "$sb" = 0 ] && passou "o registro do split-brain não existe em nenhum nó" \
                    || falhou "o registro do split-brain ainda existe em algum nó: o pg_rewind foi feito? (seção 7.6)"
    fi
    fecho "cluster refeito"
    if sql_v primario "SELECT current_setting('archive_mode') = 'on'"; then
      if sql_v primario "SELECT last_failed_time IS NULL OR last_archived_time > last_failed_time FROM pg_stat_archiver"; then
        passou "arquivamento de WAL do primario em dia depois das trocas de papel"
      else
        falhou "o arquivamento do primario está FALHANDO depois das trocas de papel (seção 7.7 e docs/faq.md)"
      fi
    fi
  fi
}

# ------------------------------------------------------------------ etapa 8
etapa_8() {
  titulo "Replicação lógica"
  rotulos "wal_level logical" "dados no logico" "DDL" "sequências" "ensaio desmontado"
  local v nl
  item "wal_level logical"
  if precisa_no_ar primario logico; then
    if sql_v primario "SELECT current_setting('wal_level') = 'logical'"; then
      passou "primario com wal_level = logical"
    else
      falhou "wal_level do primario não é logical (seção 8.1)"
    fi
    item "dados no logico"
    v=$(sql logico "SELECT current_setting('server_version_num')::int / 10000")
    nl=$(sql logico "SELECT count(*) FROM pedidos")
    if [ "$v" = 18 ] && [ "${nl:-0}" -ge 100000 ]; then
      passou "logico é PostgreSQL 18 e recebeu os pedidos do primario ($nl)"
    else
      falhou "o logico deveria ter os pedidos do primario (seção 8.4)"
    fi
    item "DDL"
    if sql_v logico "SELECT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'produtos' AND column_name = 'estoque')"; then
      passou "produtos.estoque existe no logico (o DDL foi aplicado nos dois lados)"
    else
      falhou "falta a coluna produtos.estoque no logico (seção 8.7)"
    fi
    item "sequências"
    if sql_v logico "SELECT last_value >= (SELECT max(id) FROM pedidos) FROM pedidos_id_seq"; then
      passou "sequências do logico sincronizadas (pedidos_id_seq à frente do maior id)"
    else
      falhou "a sequência pedidos_id_seq do logico está atrás dos dados (seção 8.9)"
    fi
    fecho "ensaio desmontado"
    if sql_v logico "SELECT NOT EXISTS (SELECT 1 FROM pg_subscription)" \
       && sql_v primario "SELECT NOT EXISTS (SELECT 1 FROM pg_publication)" \
       && sql_v primario "SELECT NOT EXISTS (SELECT 1 FROM pg_replication_slots WHERE slot_type = 'logical')"; then
      passou "ensaio desmontado: sem assinatura no logico, sem publicação e sem slot lógico no primario"
    else
      comecou
      falhou "sobrou assinatura, publicação ou slot lógico (seção 8.9: desmontando o ensaio)"
    fi
  fi
}

# ------------------------------------------------------------------ etapa 9
etapa_9() {
  titulo "Particionamento"
  rotulos "pedidos particionada" "chave e índice" "partição arquivada" "legado removido" "réplicas"
  local np arq t r rep sem
  item "pedidos particionada"
  if precisa_no_ar primario; then
    # a tabela nova (9.4) ou a antiga renomeada (9.5) sao rastro da etapa
    sql_v primario "SELECT to_regclass('pedidos_part') IS NOT NULL OR to_regclass('pedidos_legado') IS NOT NULL" && comecou
    np=$(sql primario "SELECT count(*) FROM pg_inherits WHERE inhparent = to_regclass('pedidos')")
    if sql_v primario "SELECT relkind = 'p' FROM pg_class WHERE oid = to_regclass('pedidos')" \
       && sql_v primario "SELECT pg_get_partkeydef('pedidos'::regclass) = 'RANGE (dt_venda)'"; then
      passou "pedidos é uma tabela particionada por faixa de dt_venda ($np partições)"
    else
      falhou "pedidos ainda não é particionada por RANGE (dt_venda) (seções 9.4 e 9.5)"
    fi
    fecho "chave e índice"
    if sql_v primario "SELECT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'pedidos_pkey' AND conrelid = to_regclass('pedidos'))" \
       && sql_v primario "SELECT EXISTS (SELECT 1 FROM pg_index x JOIN pg_attribute a ON a.attrelid = x.indrelid AND a.attnum = x.indkey[0]
                                         WHERE x.indrelid = to_regclass('pedidos') AND a.attname = 'id_pessoa')"; then
      passou "chave primária pedidos_pkey (id, dt_venda) e índice em id_pessoa"
    else
      falhou "faltam a chave primária pedidos_pkey ou o índice em id_pessoa (seções 9.6 e 9.9)"
    fi
    item "pedidos particionada"
    if sql_v primario "SELECT to_regclass('pedidos_default') IS NOT NULL AND NOT EXISTS (SELECT 1 FROM pedidos_default)"; then
      passou "partição DEFAULT vazia"
    else
      falhou "a partição pedidos_default não existe ou não está vazia (seção 9.4)"
    fi
    item "partição arquivada"
    arq=$(docker exec dbe_primario bash -c 'ls /backup/arquivo/pedidos_*.dump 2>/dev/null | head -1')
    if [ -n "$arq" ]; then
      t=$(basename "$arq" .dump)
      if sql_v primario "SELECT to_regclass('$t') IS NULL"; then
        passou "a partição mais antiga foi arquivada em /backup/arquivo e removida"
      else
        falhou "$t foi arquivada, mas ainda existe no banco (seção 9.7)"
      fi
    else
      falhou "nenhuma partição arquivada em /backup/arquivo (seção 9.7)"
    fi
    fecho "legado removido"
    if sql_v primario "SELECT to_regclass('pedidos_legado') IS NULL"; then
      passou "pedidos_legado removida"
    else
      falhou "pedidos_legado ainda existe (seção 9.9)"
    fi
    fecho "réplicas"
    # sem as replicas da etapa 5 (quem fez so as etapas do primario), nao ha o que olhar nelas
    sem=0
    for r in replica1 replica2; do tem_dados "$r" || sem=$((sem + 1)); done
    if [ "$sem" = 2 ]; then
      lembrete "replica1 e replica2 estão vazias (a etapa 5 não foi feita): não há réplica para conferir (seção 9.8)"
      ROTULOS=("pedidos particionada" "chave e índice" "partição arquivada" "legado removido")   # sem o item das replicas
    else
      rep=1
      for r in replica1 replica2; do
        [ "$(container "$r")" = running ] || marcar_fora "$r"
        no_ar "$r" && sql_v "$r" "SELECT relkind = 'p' FROM pg_class WHERE oid = to_regclass('pedidos')" || rep=0
      done
      [ "$rep" = 1 ] && passou "replica1 e replica2 também enxergam pedidos particionada" \
                     || falhou "as réplicas deveriam enxergar pedidos particionada (estão no ar? make status)"
    fi
  fi
}

# --------------------------------------------------------------------------
# resumo de UMA etapa, numa linha:  estado | nos desligados | itens
#   estado: feita | andamento | nao | fora (um no de que ela precisa esta desligado:
#           nao deu para olhar; a excecao e o meio da etapa 7, que e "andamento")
# --------------------------------------------------------------------------
resumo_da_etapa() {
  local n="$1" r rot estado marcas="" bom
  MODO=resumo; falhas=0; avisos=0; COMECOU=0; FORA=""; MEIO=0; RES=(); ROTULOS=()
  "etapa_$n"
  for rot in "${ROTULOS[@]}"; do
    bom=nao
    for r in "${RES[@]:-}"; do
      [ "${r%|*}" = "$rot" ] || continue
      if [ "${r##*|}" = f ]; then bom=f; break; fi
      bom=t
    done
    # sem rastro da etapa, nenhum item aparece como feito
    [ "$COMECOU" = 1 ] && [ "$bom" = t ] && marcas="$marcas${marcas:+   }${V}✅${F} $rot" || marcas="$marcas${marcas:+   }${C}⬜${F} $rot"
  done
  if   [ "$MEIO" = 1 ]; then estado=andamento
  elif [ -n "$FORA" ] && [ "$falhas" -gt 0 ]; then estado=fora
  elif [ "$COMECOU" = 0 ]; then estado=nao
  elif [ "$falhas" = 0 ]; then estado=feita
  else estado=andamento; fi
  printf '%s|%s|%s\n' "$estado" "${FORA# }" "$marcas"
}
