#!/usr/bin/env bash
# ==========================================================================
# (manutenção) testa os chamados do dia a dia, do jeito que o aluno faria:
#
#   make testar-cenarios            abre, reprova, pede as 3 dicas e desfaz cada chamado
#   make testar-cenarios s=PASTA    e também roda PASTA/<c>.sh (a solução) e confere que passa
#
# Com s=PASTA, cada PASTA/<c>.errada*.sh (uma solução errada ou pela metade) roda
# antes da certa e precisa ser RECUSADA; depois de cada uma, o chamado é aberto
# de novo (e roda PASTA/<c>.limpar.sh, se existir). Cada PASTA/<c>.certa*.sh (outra
# solução certa, ou um caso difícil) tem de ser APROVADA.
#
# Precisa do cluster com a trilha feita (make testar-trilha deixa assim). As
# soluções NÃO ficam neste repositório, que é público. O estado do aluno
# (.cenarios/ e chamados/) é guardado antes e devolvido no fim. Como mexe no que
# é do aluno, só roda com CI=true ou SIM=1. c=j1 testa um chamado só.
# ==========================================================================
set -uo pipefail
cd "$(dirname "$0")/.."
S="${1:-}"
if [ -n "$S" ]; then   # pasta de soluções que não existe: para aqui
  S=$(cd "$S" 2>/dev/null && pwd) || { echo "  ❌ A pasta de soluções não existe: $1"; exit 1; }
fi
bash scripts/guarda_prova.sh || exit 1
guarda=$(mktemp -d)
for x in .cenarios chamados; do [ -e "$x" ] && cp -a "$x" "$guarda/"; done
falhas=0
# "reprovado" na linha: é o que a prova no GitHub usa para contar e nomear o que falhou
fal() { echo "  ❌ $* (reprovado)"; falhas=$((falhas + 1)); }
ultima() { sed 's/\x1b\[[0-9;]*m//g' | grep -v '^make' | grep -v '^\s*$' | tail -1; }
conferir() { bash scripts/cenario.sh conferir "$1" 2>&1; }

bash scripts/cenario.sh abrir 0 >/dev/null
rm -rf .cenarios
for c in ${CHAMADOS:-j1 j2 j3 p1 p2 p3 s1 s2 s3}; do
  [ -d "cenarios/$c" ] || continue
  for f in chamado.md dica1.md dica2.md dica3.md abrir.sh desfazer.sh conferir.sh; do
    [ -f "cenarios/$c/$f" ] || fal "$c: falta cenarios/$c/$f"
  done
  grep -q '^\*\*De:\*\*' "cenarios/$c/chamado.md" || fal "$c: o chamado.md não tem **De:**"
  conferir "$c" >/dev/null && fal "$c: a conferência passou com o chamado fechado"
  if ! saida=$(bash scripts/cenario.sh abrir "$c" 2>&1); then fal "$c: não abriu: $(echo "$saida" | ultima)"; bash scripts/cenario.sh abrir 0 >/dev/null; continue; fi
  if saida=$(conferir "$c"); then fal "$c: a conferência passou sem resolver"
  else echo "  ✅ $c sem resolver não passa (aprovado): $(echo "$saida" | ultima)"; fi
  for n in 1 2 3; do bash scripts/cenario.sh dica "$c" >/dev/null || fal "$c: make dica falhou na dica $n"; done
  if [ -n "$S" ]; then
    if [ ! -f "$S/$c.sh" ]; then fal "$c: sem solução em $S/$c.sh"
    else
      for e in "$S/$c".errada*.sh; do
        [ -f "$e" ] || continue
        n=$(basename "$e" .sh)
        ( . "$e" ) >/dev/null 2>&1
        if saida=$(conferir "$c"); then fal "$c: a conferência aprovou a solução errada $n"
        else echo "  ✅ $c recusa $n (aprovado): $(echo "$saida" | ultima)"; fi
        [ -f "$S/$c.limpar.sh" ] && ( . "$S/$c.limpar.sh" ) >/dev/null 2>&1
        if ! saida=$(bash scripts/cenario.sh abrir "$c" 2>&1); then fal "$c: não reabriu depois de $n: $(echo "$saida" | ultima)"; break; fi
      done
      # outras soluções certas, ou a mesma num caso difícil: cada uma tem de passar
      for e in "$S/$c".certa*.sh; do
        [ -f "$e" ] || continue
        n=$(basename "$e" .sh)
        ( . "$e" ) >/dev/null 2>&1
        if saida=$(conferir "$c"); then echo "  ✅ $c aceita $n (aprovado)"
        else fal "$c: a conferência recusou a solução certa $n: $(echo "$saida" | ultima)"; fi
        [ -f "$S/$c.limpar.sh" ] && ( . "$S/$c.limpar.sh" ) >/dev/null 2>&1
        if ! saida=$(bash scripts/cenario.sh abrir "$c" 2>&1); then fal "$c: não reabriu depois de $n: $(echo "$saida" | ultima)"; break; fi
      done
      ( . "$S/$c.sh" ) >/dev/null 2>&1
      if saida=$(conferir "$c"); then echo "  ✅ $c aprova a solução (aprovado)"
      else fal "$c: a solução não passou: $(echo "$saida" | ultima)"; fi
      [ -f "$S/$c.limpar.sh" ] && ( . "$S/$c.limpar.sh" ) >/dev/null 2>&1
    fi
  fi
  if ! saida=$(bash scripts/cenario.sh abrir 0 2>&1); then fal "$c: não desfez: $(echo "$saida" | ultima)"; fi
done

rm -rf .cenarios chamados
cp -a "$guarda/." . 2>/dev/null
rm -rf "$guarda"
echo
if [ "$falhas" -gt 0 ]; then echo "❌ $falhas problema(s) nos chamados."; exit 1; fi
echo "✅ chamados testados${S:+ com as soluções}."
