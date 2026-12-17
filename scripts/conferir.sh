#!/usr/bin/env bash
# ==========================================================================
# make conferir e=N - "fiz certo?"
#
# Confere UMA etapa da trilha, item por item, olhando o ESTADO do cluster
# (e nao o que voce digitou). Nao altera nada: pode rodar quantas vezes
# quiser. Cada ❌ diz, entre parenteses, qual secao do roteiro resolve.
#
#   scripts/conferir.sh 0   ambiente                 (README.md)
#   scripts/conferir.sh 1   conhecer o primario      (etapas/01_primario)
#   scripts/conferir.sh 2   backup logico            (etapas/02_backup_logico)
#   scripts/conferir.sh 3   backup fisico            (etapas/03_backup_fisico)
#   scripts/conferir.sh 4   PITR                     (etapas/04_pitr)
#   scripts/conferir.sh 5   replicacao assincrona    (etapas/05_replicacao_assincrona)
#   scripts/conferir.sh 6   replicacao sincrona      (etapas/06_replicacao_sincrona)
#   scripts/conferir.sh 7   failover e switchover    (etapas/07_failover)
#   scripts/conferir.sh 8   replicacao logica        (etapas/08_replicacao_logica)
#   scripts/conferir.sh 9   particionamento          (etapas/09_particionamento)
#
# As conferencias em si estao em scripts/etapas.sh (o make status usa as
# mesmas, para mostrar o resumo de todas as etapas).
# ==========================================================================
set -uo pipefail
cd "$(dirname "$0")/.." && . scripts/comum.sh && . scripts/etapas.sh

e="${1:-}"
case "$e" in
  [0-9]) ;;
  *)  # o uso vem por ultimo: a ultima linha e a que a Jornada mostra ao aluno
    echo "As etapas: 0 ambiente | 1 primário | 2 backup lógico | 3 backup físico | 4 PITR"
    echo "           5 réplicas | 6 síncrona | 7 failover | 8 lógica | 9 particionamento"
    echo "uso: make conferir e=N   (N é a etapa, de 0 a 9)"
    exit 1 ;;
esac

if ! docker info >/dev/null 2>&1; then
  echo; erro "O Docker não está respondendo. Ele está aberto? (make verificar)"; echo; exit 1
fi
if [ "$(container primario)" = ausente ]; then
  echo; erro "O cluster não está no ar. Suba o ambiente com ${N}make subir${F} e confira de novo."; echo; exit 1
fi

# containers criados, mas todos parados (ex.: docker compose stop): nao ha o que olhar
ligados=0
for n in "${NOS[@]}"; do [ "$(container "$n")" = running ] && ligados=$((ligados + 1)); done
if [ "$ligados" = 0 ]; then
  echo; erro "Os nós do cluster estão todos desligados. Ligue com ${N}make subir${F} e confira de novo."; echo; exit 1
fi

MODO=detalhe
"etapa_$e"

# Em todo caminho, a ULTIMA linha e a do resultado: e ela que a Jornada mostra
# ao aluno. Dicas (como o FAQ) vem antes dela.
roteiro=$(roteiro_de "$e")
echo
if [ "$falhas" -gt 0 ]; then
  echo -e "   ${C}Dúvidas comuns: docs/faq.md${F}"
  echo
  echo -e "${R}❌ Etapa $e: $falhas pendência(s).${F} Cada ❌ diz, entre parênteses, o que resolve. Roteiro: $roteiro"
  echo
  exit 1
fi
if [ "$avisos" -gt 0 ]; then
  echo -e "${V}✅ Etapa $e conferida.${F} ${A}Veja o(s) lembrete(s) acima (⚠️).${F} Roteiro seguinte: $(roteiro_de $((e + 1)))"
else
  echo -e "${V}✅ Etapa $e conferida.${F} Roteiro seguinte: $(roteiro_de $((e + 1)))"
fi
echo
