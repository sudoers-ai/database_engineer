**Dica 3: como resolver.** Mova o arquivo intruso para outra pasta do `/backup` (por exemplo
`mkdir -p /backup/investigar && mv /backup/wal/<segmento> /backup/investigar/`). O
arquivador tenta de novo sozinho e esvazia a fila. Não troque o `archive_command` por um que
sobrescreve, nem por `/bin/true`: os dois escondem o problema.
