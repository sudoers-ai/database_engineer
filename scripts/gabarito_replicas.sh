#!/usr/bin/env bash
# ==========================================================================
# ATALHO: faz sozinho a etapa 5 (replica1 e replica2 como replicas do
# primario). Para quem faltou na aula da etapa 5, ou quebrou as replicas e
# quer recomecar a etapa 6 ou 7 sem refazer tudo.
#
# Ele faz exatamente o que o roteiro da etapa 5 manda:
#   1. cria o usuario replicador (se faltar);
#   2. libera a replicacao no pg_hba.conf (se faltar);
#   3. para cada replica: apaga a pasta de dados, apaga o slot antigo,
#      clona o primario com pg_basebackup e liga;
#   4. cria a tabela teste_replicacao (se faltar): a etapa 6 grava nela;
#   5. apaga a tabela teste_wal, da etapa 1 (se existir), como a secao 5.7.
# ==========================================================================
set -uo pipefail
cd "$(dirname "$0")/.." && . scripts/comum.sh

# com um chamado aberto e sem solução, o atalho apagaria o que ele pede
for a in .cenarios/*.aberto; do
  [ -f "$a" ] || continue
  c=$(basename "$a" .aberto)
  [ -f ".cenarios/$c.resolvido" ] && continue
  erro "o chamado $c está aberto. Resolva, ou desfaça com make cenario c=0, antes de usar este atalho."
  exit 1
done

echo
echo -e "${N}Criando replica1 e replica2 (a etapa 5 pronta)${F}"
echo
bash scripts/esperar.sh primario >/dev/null || exit 1
if ! sql_ok=$(sql primario "SELECT NOT pg_is_in_recovery()") || [ "$sql_ok" != t ]; then
  erro "o nó primario não é o primário agora (veja make status). Este atalho parte de um primario primário."
  exit 1
fi

sql primario "DO \$\$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'replicador') THEN
    CREATE ROLE replicador WITH LOGIN REPLICATION PASSWORD 'replica123';
  END IF; END \$\$;" >/dev/null
ok "usuário replicador"

if [ "$(sql primario "SELECT count(*) FROM pg_hba_file_rules WHERE 'replicador' = ANY(user_name)")" = 0 ]; then
  docker exec -u postgres dbe_primario bash -c \
    'echo "host replication replicador samenet scram-sha-256" >> $PGDATA/pg_hba.conf'
  sql primario "SELECT pg_reload_conf()" >/dev/null
fi
ok "pg_hba.conf libera a replicação"

for r in replica1 replica2; do
  bash scripts/zerar.sh "$r" >/dev/null || exit 1
  sql primario "SELECT pg_drop_replication_slot('$r') FROM pg_replication_slots WHERE slot_name = '$r'" >/dev/null
  docker exec -u postgres "dbe_$r" bash -c \
    "pg_basebackup -h primario -U replicador -D \$PGDATA -d 'application_name=$r' -R -Xs -C -S $r" || exit 1
  docker restart "dbe_$r" >/dev/null
  bash scripts/esperar.sh "$r" >/dev/null || exit 1
  ok "$r clonado e ligado como réplica"
done

# a tabela do "teste de fogo" da secao 5.3: os testes da etapa 6 gravam nela
sql primario "CREATE TABLE IF NOT EXISTS teste_replicacao (
    id         serial PRIMARY KEY,
    modo       text NOT NULL,
    criado_em  timestamptz DEFAULT now()
)" >/dev/null
ok "tabela teste_replicacao (a que a etapa 6 usa)"

# a secao 5.7 ("replica nao e backup") apaga a tabela do experimento da etapa 1
sql primario "DROP TABLE IF EXISTS teste_wal" >/dev/null
ok "tabela teste_wal, da etapa 1, removida (o que a seção 5.7 faz)"

sleep 2
bash scripts/status.sh
