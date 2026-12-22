#!/usr/bin/env bash
# ==========================================================================
# make limpar - APAGA os containers e os volumes DESTE projeto e so deles.
# Lista antes o que vai apagar e pede confirmacao.
#
#   make limpar            pergunta antes
#   make limpar SIM=1      sem perguntar (para scripts)
# ==========================================================================
set -uo pipefail
cd "$(dirname "$0")/.."
V="\033[92m"; R="\033[91m"; N="\033[1m"; F="\033[0m"
PERFIS=""

projeto=$(docker compose config 2>/dev/null | sed -n 's/^name: *//p' | head -1)
if [ -z "$projeto" ]; then
  echo -e "  ${R}❌${F} não consegui ler o docker-compose.yml. O Docker está aberto? (make verificar)"; exit 1
fi

containers=$(docker ps -a --filter "label=com.docker.compose.project=$projeto" --format '{{.Names}}' 2>/dev/null | sort)
volumes=""
for v in $(docker compose $PERFIS config --volumes 2>/dev/null | sort); do
  volumes="$volumes $(docker volume ls -q --filter "label=com.docker.compose.project=$projeto" --filter "label=com.docker.compose.volume=$v" 2>/dev/null)"
done
volumes=$(echo $volumes)

echo
if [ -z "$containers$volumes" ]; then
  echo "  Nada para apagar: o ambiente deste repositório não existe."
  echo; exit 0
fi
echo -e "${N}Vai ser APAGADO (sem volta):${F}"
for c in $containers; do printf "  container  %s\n" "$c"; done
for v in $volumes; do
  case "$v" in
    *_pg_primario) o="o banco de produção" ;;
    *_pg_replica1) o="a réplica 1" ;;
    *_pg_replica2) o="a réplica 2" ;;
    *_pg_restauracao) o="o nó de restauração" ;;
    *_pg_logico) o="o nó da replicação lógica" ;;
    *_backups) o="os dumps, os backups físicos e o arquivo de WAL" ;;
    *) o="" ;;
  esac
  printf "  volume     %-40s %s\n" "$v" "$o"
done
echo
echo "  Os arquivos da pasta do repositório (entregas/) não são apagados."
echo "  Só quer encerrar? Use make derruba: ele mantém os dados."
echo

if [ "${SIM:-}" != "1" ]; then
  read -r -p "  Para confirmar, digite APAGAR: " resposta
  if [ "$resposta" != "APAGAR" ]; then
    echo "  Nada foi apagado."; echo; exit 0
  fi
fi
if ! docker compose $PERFIS down -v; then
  echo; echo -e "  ${R}❌${F} o Docker não conseguiu apagar tudo: leia a mensagem acima e rode make limpar de novo."; echo; exit 1
fi
# o chamado aberto morreu com o cluster (o que já foi resolvido continua na lista)
rm -f .cenarios/*.aberto .cenarios/*.pronto .cenarios/*.dados 2>/dev/null
echo
echo -e "  ${V}✅${F} ambiente apagado. Para recomeçar: make subir"
echo
