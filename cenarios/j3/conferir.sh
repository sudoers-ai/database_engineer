# j3: sem slot esquecido, réplicas protegidas e teto
parados=$(q primario "SELECT coalesce(string_agg(slot_name, ', '), '') FROM pg_replication_slots WHERE NOT active AND slot_name NOT IN ('replica1', 'replica2')")   # as réplicas: abaixo, com espera
[ -z "$parados" ] && passou "nenhum slot parado segurando WAL" || falhou "ainda há slot sem ninguém lendo: $parados"
for r in replica1 replica2; do
  ate 10 replica_ligada "$r" && passou "$r continua recebendo o WAL, com o slot dela" \
    || falhou "$r não está mais recebendo o WAL pelo slot dela (seções 5.2 e 5.4 da etapa 5; para clonar de novo: make cenario c=0 e docs/faq.md, Quebrei as réplicas)"
done
teto=$(q primario "SELECT setting::bigint FROM pg_settings WHERE name = 'max_slot_wal_keep_size'")
if [ "${teto:--1}" -ge 256 ] 2>/dev/null; then passou "um slot esquecido agora retém no máximo ${teto} MB"
elif [ "${teto:--1}" -lt 0 ] 2>/dev/null; then falhou "ainda não há teto: um slot esquecido pode encher o disco (max_slot_wal_keep_size; depois recarregue)"
else falhou "o teto está baixo demais (${teto} MB): uma réplica que atrasar um pouco perde o slot. Use pelo menos 256 MB"; fi
