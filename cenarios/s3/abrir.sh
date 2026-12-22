# s3: particionamento sem manutenção, com linhas novas presas na DEFAULT
precisa_primario
marca_criar
q_sessao primario >/dev/null <<'SQL' || recusa "Não consegui montar o problema."
DROP SCHEMA IF EXISTS chamados_arquivo CASCADE;
DROP TABLE IF EXISTS chamados.eventos;
CREATE SCHEMA chamados_arquivo;
CREATE TABLE chamados.eventos (
    id          bigserial,
    tipo        text NOT NULL,
    ocorrido_em timestamp NOT NULL,
    PRIMARY KEY (id, ocorrido_em)
) PARTITION BY RANGE (ocorrido_em);
CREATE TABLE chamados.eventos_default PARTITION OF chamados.eventos DEFAULT;
DO $$
DECLARE m date;
BEGIN
  FOR i IN REVERSE 16..2 LOOP
    m := (date_trunc('month', current_date) - make_interval(months => i))::date;
    EXECUTE format('CREATE TABLE chamados.eventos_%s PARTITION OF chamados.eventos FOR VALUES FROM (%L) TO (%L)',
                   to_char(m, 'YYYY_MM'), m, m + interval '1 month');
  END LOOP;
END $$;
INSERT INTO chamados.eventos (tipo, ocorrido_em)
SELECT (ARRAY['visita', 'carrinho', 'compra'])[1 + g % 3],
       date_trunc('month', current_date) - make_interval(months => i) + (g % 27) * interval '1 day' + (g % 24) * interval '1 hour'
  FROM generate_series(0, 16) i, generate_series(1, 200) g;
SQL
# o mês da abertura: a conferência pode rodar depois de o mês virar
guardar mes "$(q primario "SELECT date_trunc('month', max(ocorrido_em))::date FROM chamados.eventos")"
guardar total "$(q primario "SELECT count(*) || ' ' || sum(id) || ' ' || sum(extract(epoch FROM ocorrido_em))::bigint FROM chamados.eventos")"
