**Dica 2: o que está errado.** O `COMMIT` espera a confirmação de réplicas síncronas
(`SyncRep`), e a regra em `synchronous_standby_names` pede mais confirmações do que as
réplicas que existem. Leia a regra com calma: quantas, e de quais nomes?
