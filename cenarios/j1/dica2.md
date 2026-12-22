**Dica 2: o que está errado.** Um programa alterou linhas do catálogo e ficou parado, sem
`COMMIT` nem `ROLLBACK` (`idle in transaction`). O reajuste precisa das mesmas linhas e
está esperando por ele. O relatório é demorado, mas não segura ninguém.
