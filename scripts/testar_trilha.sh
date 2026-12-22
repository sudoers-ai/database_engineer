#!/usr/bin/env bash
# ==========================================================================
# (manutenção) make testar-trilha: num cluster zerado, nenhuma etapa que conta
# passa sem o aluno fazer nada; depois a trilha é seguida como está escrita
# (tests/seguir_trilha.py) e cada etapa tem de passar.
#
# APAGA o cluster e sobe de novo: só roda com CI=true ou SIM=1.
# ==========================================================================
set -uo pipefail
cd "$(dirname "$0")/.."
bash scripts/guarda_prova.sh || exit 1
make --no-print-directory limpar SIM=1 || exit 1
make --no-print-directory subir || exit 1
falhas=0
for e in 1 2 3 4 5 6 7 8 9; do
  if bash scripts/conferir.sh "$e" >/dev/null 2>&1; then
    echo "  ❌ etapa $e passa sem nada feito (reprovado)"; falhas=$((falhas + 1))
  else
    echo "  ✅ etapa $e sem nada feito não passa (aprovado)"
  fi
done
[ "$falhas" = 0 ] || exit 1
python3 tests/seguir_trilha.py || exit 1
for e in 0 1 2 3 4 5 6 7 8 9; do
  if bash scripts/conferir.sh "$e" >/dev/null 2>&1; then echo "  ✅ etapa $e depois da trilha (aprovado)"
  else echo "  ❌ etapa $e não passa depois da trilha (reprovado)"; falhas=$((falhas + 1)); fi
done
[ "$falhas" = 0 ] || exit 1
echo "✅ trilha testada."
