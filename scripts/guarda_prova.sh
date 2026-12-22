#!/usr/bin/env bash
# As provas de manutenção mexem no que é do aluno (o cluster, .cenarios/ e
# chamados/). Só rodam com CI=true (o GitHub já define) ou SIM=1.
[ "${CI:-}" = true ] && exit 0
[ "${SIM:-}" = 1 ] && exit 0
echo "Nada foi apagado. As provas mexem no seu cluster e nos seus chamados: rode só numa cópia de teste, com SIM=1."
exit 1
