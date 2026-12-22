**Dica 2: o que fazer.** Primeiro exporte da `replica1` as vendas que o `primario` não tem e
carregue-as nele **sem** o `id` antigo, deixando a sequência numerar. Só depois reconstrua a
`replica1`: com o `pg_rewind` (seção 7.6) ou do zero, com o `pg_basebackup` (seção 5.2).
Reconstruir apaga o que só ela tem.
