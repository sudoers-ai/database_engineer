**Dica 1: onde olhar.** Tente criar à mão a partição do mês corrente e leia o erro: o
PostgreSQL não cria a partição se a `DEFAULT` já guarda linhas daquele mês (etapa 9). As
partições e os limites estão em `pg_inherits` e `pg_class.relpartbound`.
