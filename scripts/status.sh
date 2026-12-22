#!/usr/bin/env bash
# ==========================================================================
# make status - o retrato do cluster e "onde eu parei?"
#
# 1) O RETRATO: o estado de cada no, do ponto de vista de um DBA:
#   - o container esta no ar? o PostgreSQL aceita conexoes?
#   - ele e PRIMARIO (aceita escrita) ou REPLICA (so leitura)?
#   - em que TIMELINE e em que posicao do WAL (LSN) ele esta?
#   - de quem ele recebe o WAL? quantas replicas estao ligadas nele?
#
# 2) A TRILHA: para cada etapa, o que ja foi feito (✅) e o que falta (⬜), e
#    qual e a proxima etapa. Usa as mesmas conferencias do make conferir e=N
#    (scripts/etapas.sh). So le: nao altera nada.
#
#   scripts/status.sh            o retrato e a trilha
#   scripts/status.sh retrato    so o retrato
# ==========================================================================
set -uo pipefail
cd "$(dirname "$0")/.." && . scripts/comum.sh && . scripts/etapas.sh

CONSULTA="
SELECT
  CASE WHEN NOT pg_is_in_recovery() THEN 'primário'
       WHEN (pg_stat_file('standby.signal', true)).modification IS NOT NULL THEN 'réplica'
       ELSE 'recuperando' END,
  CASE WHEN pg_is_in_recovery()
       THEN coalesce((SELECT received_tli FROM pg_stat_wal_receiver),
                     (SELECT timeline_id FROM pg_control_checkpoint()))
       ELSE ('x' || substr(pg_walfile_name(pg_current_wal_lsn()), 1, 8))::bit(32)::int END,
  CASE WHEN pg_is_in_recovery() THEN pg_last_wal_replay_lsn() ELSE pg_current_wal_lsn() END,
  coalesce((SELECT sender_host FROM pg_stat_wal_receiver WHERE status = 'streaming'), '-'),
  (SELECT count(*) FROM pg_stat_replication),
  current_setting('server_version_num')::int / 10000"

# ------------------------------------------------------------- 1) o retrato
# cabecalho escrito ja alinhado: o printf conta bytes, e os acentos ocupam 2
echo
echo -e "${N}NÓ           SITUAÇÃO               PAPEL        TL  LSN          LÊ DE      RÉPLICAS PG${F}"
for n in "${NOS[@]}"; do
  estado=$(container "$n")
  if [ "$estado" = "ausente" ]; then
    printf "%-12s ${C}%-22s${F}\n" "$n" "não criado (make subir)"
  elif [ "$estado" != "running" ]; then
    printf "%-12s ${R}%-22s${F}\n" "$n" "desligado"
  elif ! tem_dados "$n"; then
    printf "%-12s ${A}%-22s${F}\n" "$n" "esperando dados"
  elif ! no_ar "$n"; then
    printf "%-12s ${A}%-22s${F}\n" "$n" "iniciando..."
  else
    IFS='|' read -r papel tl lsn origem replicas versao <<< "$(sql "$n" "$CONSULTA")"
    # "primário" e "réplica" tem acento: 1 espaco a mais de largura no printf
    printf "%-12s ${V}%-22s${F} %-13s %-3s %-12s %-10s %-8s %-3s\n" \
      "$n" "no ar" "$papel" "$tl" "$lsn" "$origem" "$replicas" "$versao"
  fi
done
echo
[ "${1:-}" = retrato ] && exit 0

# -------------------------------------------------------------- 2) a trilha
if [ "$(container primario)" = ausente ]; then
  echo -e "  O cluster não está no ar. Suba o ambiente com ${N}make subir${F}"
  echo -e "  ${C}(o seu progresso fica guardado entre uma aula e outra).${F}"
  echo; exit 0
fi

# as 9 etapas sao conferidas ao mesmo tempo, cada uma num processo
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
for i in 1 2 3 4 5 6 7 8 9; do
  ( resumo_da_etapa "$i" > "$tmp/$i" 2>/dev/null ) &
done
wait

echo -e "${N}A TRILHA${F}   ${C}✅ feito   ⬜ falta${F}"
echo -e "${C}Etapas que contam: 1 a 9 (a etapa 0, o ambiente, é a base e não conta)${F}"
feitas=""; andamento=""; nao=""; fora_de=""; desligados=""
for i in 1 2 3 4 5 6 7 8 9; do
  estado=nao; fora=""; marcas=""
  IFS='|' read -r estado fora marcas < "$tmp/$i"
  case "$estado" in
    feita)     feitas="$feitas $i" ;;
    andamento) andamento="$andamento $i" ;;
    fora)      fora_de="$fora_de${fora_de:+, }$i"
               for n in $fora; do case " $desligados " in *" $n "*) ;; *) desligados="$desligados $n" ;; esac; done
               marcas="${C}não deu para olhar: nó desligado (${fora// /, })${F}" ;;
    *)         nao="$nao $i" ;;
  esac
  # o nome tem acentos (2 bytes cada): alinha na mao, contando caracteres
  nome=$(nome_de "$i")
  printf "  ${N}%s %s${F}%*s  " "$i" "$nome" $((15 - ${#nome})) ""
  echo -e "$marcas"
done
echo

# ---------------------------------------------------------- a proxima etapa
# 1o: uma etapa comecada e nao terminada. Se houver mais de uma, vale a mais
#     adiantada: no meio da etapa 7, por exemplo, a 5 e a 6 "desandam" por
#     um tempo (o primario cai de proposito), e isso faz parte do roteiro;
# 2o: a primeira que ainda nao foi comecada.
proxima=""
for i in $andamento; do proxima=$i; done
if [ -z "$proxima" ]; then
  for i in $nao; do proxima=$i; break; done
fi
desligados="${desligados# }"

if [ -n "$fora_de" ] && [ "${proxima:-0}" != 7 ]; then
  # ha etapa que nao deu para olhar, e nao e o meio da etapa 7
  ligados=0
  for n in "${NOS[@]}"; do [ "$(container "$n")" = running ] && ligados=$((ligados + 1)); done
  if [ "$ligados" = 0 ]; then
    echo -e "  ${A}➡️  Os nós do cluster estão todos desligados.${F}"
    echo -e "     Ligue o cluster com ${N}make subir${F} e rode ${N}make status${F} de novo."
  else
    echo -e "  ${A}➡️  Não deu para olhar a(s) etapa(s) $fora_de: há nó desligado no retrato acima (${desligados// /, }).${F}"
    echo -e "     Ligue com ${N}make ligar n=${desligados%% *}${F} e rode ${N}make status${F} de novo."
    echo -e "     ${C}(Se você está no meio da etapa 7, nó desligado faz parte do roteiro: siga o roteiro.)${F}"
  fi
elif [ -z "$proxima" ]; then
  echo -e "  ${V}🏁 Trilha concluída: as 9 etapas estão feitas.${F} Agora são os desafios: $DESAFIOS"
else
  case " $andamento " in
    *" $proxima "*) echo -e "  ${N}➡️  Você está no meio da etapa $proxima - $(titulo_de "$proxima"):${F} $(roteiro_de "$proxima")" ;;
    *)              echo -e "  ${N}➡️  Continue na etapa $proxima - $(titulo_de "$proxima"):${F} $(roteiro_de "$proxima")" ;;
  esac
  echo -e "     ${C}O que falta nela, item por item: make conferir e=$proxima${F}"

  # etapas que ficaram para tras (nao comecadas, antes da etapa atual)
  puladas=""
  for i in $nao; do
    [ "$i" -lt "$proxima" ] && puladas="$puladas${puladas:+, }$i"
  done
  [ -n "$puladas" ] && echo -e "     ${C}Ainda não feita(s), antes dela: etapa(s) $puladas${F}"

  # as etapas 6 e 7 precisam das replicas da etapa 5 (no ligado e vazio = replica nunca criada)
  if [ "$proxima" = 6 ] || [ "$proxima" = 7 ]; then
    vazias=0
    for n in replica1 replica2; do
      [ "$(container "$n")" = running ] && ! tem_dados "$n" && vazias=$((vazias + 1))
    done
    if [ "$vazias" -gt 0 ]; then
      echo -e "     ${A}As etapas 6 e 7 precisam das duas réplicas da etapa 5. Faltou àquela aula?${F}"
      echo -e "     ${A}Faça antes a etapa 5: etapas/05_replicacao_assincrona/README.md${F}"
    fi
  fi
  # a etapa 8 usa o usuario replicador, criado na secao 5.1
  if [ "$proxima" = 8 ] && [ "$(sql primario "SELECT count(*) FROM pg_roles WHERE rolname = 'replicador'")" = 0 ]; then
    echo -e "     ${A}A etapa 8 usa o usuário replicador, criado na etapa 5 (seção 5.1). Faltou àquela aula?${F}"
    echo -e "     ${A}Crie-o pela seção 5.1: etapas/05_replicacao_assincrona/README.md${F}"
  fi
fi
echo

# ------------------------------------------------- extras e chamados do dia a dia
echo -e "  ${C}Extra (não conta): os desafios de $DESAFIOS${F}"
resolvidos=$(ls .cenarios/*.resolvido 2>/dev/null | wc -l | tr -d ' ')
abertos=""
for a in .cenarios/*.pronto; do
  [ -f "$a" ] || continue
  c=$(basename "$a" .pronto)
  [ -f ".cenarios/$c.resolvido" ] || abertos="$abertos $c"
done
echo -e "  ${N}Chamados do dia a dia:${F} $resolvidos de 9 resolvidos${abertos:+ · aberto:$abertos}   ${C}(make cenarios)${F}"
echo
