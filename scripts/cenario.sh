#!/usr/bin/env bash
# ==========================================================================
# Os chamados do dia a dia: um problema de verdade, criado no seu cluster.
#
#   make cenario c=j1     abre o chamado j1 (cria o problema e mostra o pedido)
#   make dica c=j1        a próxima dica (são 3: onde olhar, o que está errado,
#                         como resolver)
#   make conferir c=j1    resolveu? sem estragar o resto?
#   make cenarios         os chamados: abertos, resolvidos e as dicas vistas
#   make cenario c=0      desfaz o chamado aberto (os seus arquivos ficam)
#
# Um chamado aberto de cada vez: os defeitos mexem no mesmo cluster. Cada
# chamado é uma pasta em cenarios/<c>/ (veja cenarios/README.md). O estado
# fica em .cenarios/, fora do git. O repositório não sabe de tokens: o
# relógio, o preço das dicas e os tokens de conhecimento são da Jornada.
# ==========================================================================
set -uo pipefail
cd "$(dirname "$0")/.." && . scripts/comum.sh && . scripts/chamados.sh

ORDEM="j1 j2 j3 p1 p2 p3 s1 s2 s3"
mkdir -p "$ESTADO"

# negrito de verdade (bytes), para o sed do md(); \140 é a crase
NB=$(printf '\033[1m'); NF=$(printf '\033[0m'); CRASE=$(printf '\140')

existentes() { local c; for c in $ORDEM; do [ -f "cenarios/$c/chamado.md" ] && echo "$c"; done; return 0; }
existe()     { [ -n "$1" ] && [ -f "cenarios/$1/chamado.md" ]; }
titulo()     { sed -n 's/^# //p' "cenarios/$1/chamado.md" | head -1; }
md() {   # markdown simples, legível no terminal
  sed -E -e '/^[[:space:]]*<!--.*-->[[:space:]]*$/d' -e "s/^#+ (.*)/${NB}\1${NF}/" -e "s/\*\*([^*]+)\*\*/${NB}\1${NF}/g" \
         -e 's/^>/│/' -e 's/^/  /' "$1" | tr -d "$CRASE"
}
desconhecido() {
  echo -e "${R}❌ Chamado desconhecido: ${1:-(vazio)}.${F} Os que existem: $(existentes | tr '\n' ' ')"
  exit 1
}

# desfaz um chamado e esquece o estado dele
fechar() {
  local x="$1"
  ( CHAMADO=$x; . "cenarios/$x/desfazer.sh" ) || return 1
  rm -f "$ESTADO/$x.aberto" "$ESTADO/$x.pronto" "$ESTADO/$x.dados"
  limpar_schema
}

# -------------------------------------------------------------- comandos
abrir() {
  local c="$1" x feitos=""
  if [ "$c" = 0 ]; then
    for x in $(existentes); do
      [ -f "$ESTADO/$x.aberto" ] || continue
      fechar "$x" || { echo -e "${R}❌ Não consegui desfazer o chamado $x. O cluster está no ar? (make subir)${F}"; exit 1; }
      feitos="$feitos $x"
    done
    if [ -z "$feitos" ]; then echo "  Nenhum chamado aberto. Para ver todos: make cenarios"; return 0; fi
    echo -e "${V}✅ Desfeito(s):$feitos.${F} Os seus arquivos em chamados/ continuam lá."
    return 0
  fi
  existe "$c" || desconhecido "$c"
  for x in $(existentes); do
    [ -f "$ESTADO/$x.aberto" ] && [ "$x" != "$c" ] || continue
    if [ -f "$ESTADO/$x.resolvido" ]; then
      echo -e "  ${C}Guardando o chamado $x (já resolvido) antes de abrir o $c...${F}"
      fechar "$x" || recusa "Não consegui desfazer o chamado $x."
    else
      recusa "O chamado $x ainda está aberto. Resolva, ou desfaça com: make cenario c=0"
    fi
  done
  [ -f "$ESTADO/$c.aberto" ] && { fechar "$c" || recusa "Não consegui recomeçar o chamado $c."; }
  rm -f "$ESTADO/$c.resolvido" "$ESTADO/$c.dados" "$ESTADO/$c.pronto"
  if ! ( CHAMADO=$c; . "cenarios/$c/abrir.sh" ); then
    [ -f "$ESTADO/$c.aberto" ] && echo -e "  ${C}Antes de tentar de novo, desfaça o que ficou pela metade: make cenario c=0${F}"
    exit 1
  fi
  if [ -f "cenarios/$c/consulta.sql" ]; then
    mkdir -p chamados
    if [ -f "chamados/$c.sql" ] && ! cmp -s "chamados/$c.sql" "cenarios/$c/consulta.sql"; then
      cp "chamados/$c.sql" "chamados/$c.anterior.sql"
      echo -e "  ${C}A versão que você tinha de chamados/$c.sql ficou em chamados/$c.anterior.sql${F}"
    fi
    cp "cenarios/$c/consulta.sql" "chamados/$c.sql"
  fi
  date +%Y-%m-%dT%H:%M:%S > "$ESTADO/$c.pronto"
  echo
  md "cenarios/$c/chamado.md"
  echo
  echo -e "  ${N}✅ Conferir:${F} make conferir c=$c      ${N}💡 Travou?${F} make dica c=$c"
  echo
  echo -e "${V}✅ Chamado $c aberto.${F}"
}

dica() {
  local c="$1" n i
  existe "$c" || desconhecido "$c"
  if [ ! -f "$ESTADO/$c.pronto" ] && [ ! -f "$ESTADO/$c.resolvido" ]; then
    echo -e "${R}❌ Abra o chamado primeiro:${F} make cenario c=$c"; exit 1
  fi
  n=$(cat "$ESTADO/$c.dicas" 2>/dev/null || echo 0)
  if [ "$n" -ge 3 ]; then
    echo "  Você já viu as 3 dicas. Aqui estão de novo:"; echo
    for i in 1 2 3; do md "cenarios/$c/dica$i.md"; echo; done
    return 0
  fi
  n=$((n + 1))
  echo; md "cenarios/$c/dica$n.md"; echo
  echo "$n" > "$ESTADO/$c.dicas"
  if [ "$n" -lt 3 ]; then echo -e "  ${C}(dica $n de 3; a próxima: make dica c=$c)${F}"; else echo -e "  ${C}(dica 3 de 3)${F}"; fi
}

listar() {
  local nivel l nome deste c s d
  echo; echo -e "  ${N}Chamados do dia a dia${F}  ${C}(abra um com: make cenario c=j1)${F}"
  for nivel in "j:🟢 Júnior" "p:🟡 Pleno" "s:🔴 Sênior"; do
    l=${nivel%%:*}; nome=${nivel#*:}; echo
    deste=$(existentes | grep "^$l" || true)
    if [ -z "$deste" ]; then echo -e "  $nome  ${C}(ainda não chegaram)${F}"; continue; fi
    echo "  $nome"
    for c in $deste; do
      if [ -f "$ESTADO/$c.resolvido" ]; then s="${V}✅ resolvido${F}"
      elif [ -f "$ESTADO/$c.aberto" ]; then s="${A}⏳ aberto${F}"
      else s="${C}—${F}"; fi
      d=$(cat "$ESTADO/$c.dicas" 2>/dev/null || echo 0)
      [ "$d" -gt 0 ] && s="$s ${C}· $d dica(s)${F}"
      echo -e "    $c  $(titulo "$c")  $s"
    done
  done
  echo
}

conferir() {
  local c="$1"
  existe "$c" || desconhecido "$c"
  if [ ! -f "$ESTADO/$c.pronto" ]; then
    echo -e "${R}❌ O chamado $c não está aberto. Abra com: make cenario c=$c${F}"; exit 1
  fi
  echo; echo -e "  ${N}$c${F} — $(titulo "$c")"
  CHAMADO=$c
  precisa_no_ar primario
  marca_confere
  . "cenarios/$c/conferir.sh"
  echo
  if [ -n "$FALHAS" ]; then echo -e "${R}❌ Ainda não: $FALHAS${F}"; exit 1; fi
  date +%Y-%m-%dT%H:%M:%S > "$ESTADO/$c.resolvido"
  echo -e "  ${C}Quando quiser, make cenario c=0 limpa o que o chamado criou.${F}"
  echo -e "${V}✅ Chamado $c resolvido.${F}"
}

case "${1:-}" in
  abrir|conferir)
    docker info >/dev/null 2>&1 || { echo -e "${R}❌ O Docker não está respondendo. Ele está aberto? (make verificar)${F}"; exit 1; }
    "$1" "$(echo "${2:-}" | tr 'A-Z' 'a-z')" ;;
  dica)   dica "$(echo "${2:-}" | tr 'A-Z' 'a-z')" ;;
  listar) listar ;;
  *) echo "uso: bash scripts/cenario.sh abrir|dica|conferir <c>   |   bash scripts/cenario.sh listar"; exit 2 ;;
esac
