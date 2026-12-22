**Dica 2: o caminho.** Para cada mês que falta: crie uma tabela solta (`LIKE chamados.eventos
INCLUDING ALL`), mova para ela as linhas da `DEFAULT` daquele mês (`DELETE ... RETURNING`
dentro de um `INSERT`) e só então faça o `ATTACH PARTITION`. Os meses que faltam são os da
`DEFAULT` mais os 4 a partir de `hoje`. Para arquivar: `DETACH PARTITION` e `SET SCHEMA`.
