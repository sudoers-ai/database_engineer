**Dica 3: como resolver.** Em `plpgsql`: percorra
`SELECT DISTINCT date_trunc('month', ocorrido_em)::date FROM <default> UNION SELECT (date_trunc('month', hoje) + make_interval(months => i))::date FROM generate_series(0, 3) i`;
para cada mês `m`, se `to_regclass(format('chamados.eventos_%s', to_char(m, 'YYYY_MM')))` for nulo
(e o mês não estiver arquivado), crie, mova e anexe `FOR VALUES FROM (m) TO (m + interval '1 month')`
com `EXECUTE format(...)`. Depois, para cada partição mensal anterior a
`date_trunc('month', hoje) - interval '12 months'`, desanexe e mova para `chamados_arquivo`.
Use o nome `eventos_AAAA_MM`, o mesmo das que já existem.
