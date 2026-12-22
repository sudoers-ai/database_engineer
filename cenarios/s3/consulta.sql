-- s3: a rotina mensal da tabela chamados.eventos.
-- Instale com: make sql n=primario f=chamados/s3.sql
-- Rode com:    SELECT chamados.manter_eventos(current_date);
--
-- hoje: o dia em que a rotina está rodando (não use current_date lá dentro:
-- a conferência chama a função com outras datas).
CREATE SCHEMA IF NOT EXISTS chamados_arquivo;

CREATE OR REPLACE FUNCTION chamados.manter_eventos(hoje date)
RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
    -- 1) as partições que faltam (o mês de hoje, os 3 seguintes e o que está na DEFAULT)
    -- 2) o que passou de 12 meses vai para chamados_arquivo
    RAISE EXCEPTION 'manter_eventos ainda não foi escrita';
END;
$$;
