# s3: o estado de hoje e, numa transação desfeita, o mês que vem
s3_def() { q primario "SELECT c.oid::regclass FROM pg_inherits i JOIN pg_class c ON c.oid = i.inhrelid
  WHERE i.inhparent = to_regclass('chamados.eventos') AND pg_get_expr(c.relpartbound, c.oid) = 'DEFAULT'"; }
# todas as linhas: as que estão no ar e as arquivadas
s3_todas() {
  local u
  u=$(q primario "SELECT coalesce(string_agg(format('SELECT id, ocorrido_em FROM %I.%I', n.nspname, c.relname), ' UNION ALL '), '')
    FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'chamados_arquivo' AND c.relkind IN ('r', 'p') AND NOT c.relispartition")
  echo "SELECT count(*) || ' ' || sum(id) || ' ' || sum(extract(epoch FROM ocorrido_em))::bigint FROM (SELECT id, ocorrido_em FROM chamados.eventos${u:+ UNION ALL $u}) t"
}
def=$(s3_def)
# A função pode ter rodado no mês da abertura ou num mês depois. Nos dois casos:
# nada no ar com mais de 12 meses antes da abertura, e nada faltando dos últimos
# 12 meses de hoje (200 eventos por mês, até o mês da abertura)
mes=$(ler mes)
[ -n "$mes" ] || mes=$(q primario "SELECT date_trunc('month', current_date)::date")   # chamado aberto antes
velho="(date '$mes' - interval '12 months')"
cheios=$(q primario "SELECT 200 * greatest(0, 13 - (extract(year FROM age(date_trunc('month', current_date), date '$mes')) * 12
  + extract(month FROM age(date_trunc('month', current_date), date '$mes')))::int)")
if [ "$(q primario "SELECT to_regprocedure('chamados.manter_eventos(date)') IS NOT NULL")" != t ]; then
  falhou "a função chamados.manter_eventos(date) não existe (make sql n=primario f=chamados/s3.sql)"
elif [ -z "$def" ]; then
  falhou "a tabela chamados.eventos precisa continuar particionada, com a partição DEFAULT"
else
  [ "$(q primario "SELECT count(*) FROM $def")" = 0 ] && passou "a partição DEFAULT está vazia" \
    || falhou "a partição DEFAULT ainda guarda eventos (rode SELECT chamados.manter_eventos(current_date);)"
  [ "$(q primario "$(s3_todas)")" = "$(ler total)" ] && passou "nenhum evento se perdeu nem se repetiu" \
    || falhou "o que está no ar mais o que está em chamados_arquivo não bate com o que havia: algum evento se perdeu ou se repetiu"
  [ "$(q primario "SELECT count(*) FROM chamados.eventos WHERE ocorrido_em < $velho")" = 0 ] \
    && [ "$(q primario "SELECT count(*) FROM pg_inherits i JOIN pg_class c ON c.oid = i.inhrelid WHERE i.inhparent = 'chamados.eventos'::regclass
          AND (regexp_match(pg_get_expr(c.relpartbound, c.oid), 'TO \(''([^'']+)'''))[1]::timestamp <= $velho")" = 0 ] \
    && passou "no ar ficaram o mês corrente e os 12 anteriores" || falhou "há partição ou evento com mais de 12 meses ainda em chamados.eventos"
  [ "$(q primario "SELECT count(*) FROM chamados.eventos WHERE ocorrido_em >= date_trunc('month', current_date) - interval '12 months'
      AND ocorrido_em < date '$mes' + interval '1 month'")" = "$cheios" ] \
    && passou "os 13 meses do ar estão completos" || falhou "faltam eventos dos últimos 13 meses em chamados.eventos: arquivou demais"
  # o próximo caso: outra rodada no mesmo dia, e daqui a 5 meses
  todas=$(s3_todas)
  # o limite de tempo é do servidor: um WHEN OTHERS da função não pega o cancelamento
  saida=$(q_sessao primario <<SQL
SET statement_timeout = '30s';
BEGIN;
SELECT chamados.manter_eventos(current_date);
SELECT 'antes|' || count(*) FROM pg_inherits WHERE inhparent = 'chamados.eventos'::regclass;
SELECT chamados.manter_eventos(current_date);
SELECT 'denovo|' || count(*) FROM pg_inherits WHERE inhparent = 'chamados.eventos'::regclass;
INSERT INTO chamados.eventos (tipo, ocorrido_em)
VALUES ('conferencia', date_trunc('month', current_date) + interval '6 months 3 days');
SELECT chamados.manter_eventos((current_date + interval '5 months')::date);
-- a função pode trocar a DEFAULT por outra: vale a que existe agora
SELECT 'default|' || coalesce((SELECT (SELECT count(*) FROM chamados.eventos e WHERE e.tableoid = c.oid)::text
  FROM pg_inherits i JOIN pg_class c ON c.oid = i.inhrelid
 WHERE i.inhparent = 'chamados.eventos'::regclass AND pg_get_expr(c.relpartbound, c.oid) = 'DEFAULT'), 'sem DEFAULT');
SELECT 'frente|' || count(*) FROM generate_series(5, 8) i
 WHERE EXISTS (SELECT 1 FROM pg_inherits h JOIN pg_class c ON c.oid = h.inhrelid
   WHERE h.inhparent = 'chamados.eventos'::regclass
     AND (regexp_match(pg_get_expr(c.relpartbound, c.oid), 'FROM \(''([^'']+)'''))[1]::timestamp
         = date_trunc('month', current_date) + make_interval(months => i));
SELECT 'velhos|' || count(*) FROM chamados.eventos WHERE ocorrido_em < date_trunc('month', current_date) - interval '7 months';
ROLLBACK;
SQL
)
  rc=$?
  if [ $rc -ne 0 ] && grep -q 'statement timeout' <<< "$saida"; then
    falhou "a função não termina: passou de 30 s sem acabar (há um laço que não avança?)"
  elif [ $rc -ne 0 ]; then
    falhou "a função dá erro ao rodar de novo ou daqui a 5 meses: $(echo "$saida" | grep -m1 -E 'ERROR' | sed 's/^.*ERROR: *//')"
  else
    v() { echo "$saida" | sed -n "s/^$1|//p"; }
    [ "$(v antes)" = "$(v denovo)" ] && passou "rodar de novo no mesmo dia não muda nada" || falhou "rodar de novo no mesmo dia muda as partições"
    [ "$(v default)" = 0 ] && [ "$(v frente)" = 4 ] && passou "daqui a 5 meses ela cria o que falta e esvazia a DEFAULT" \
      || falhou "daqui a 5 meses faltam partições à frente ou sobra evento na DEFAULT"
    [ "$(v velhos)" = 0 ] && passou "daqui a 5 meses ela arquiva o que passou dos 12 meses" || falhou "daqui a 5 meses o que passou de 12 meses continua no ar"
  fi
  [ "$(q primario "$todas")" = "$(ler total)" ] || falhou "a conferência desfez o teste, mas os dados mudaram: a função não pode usar dblink nem COMMIT"
fi
