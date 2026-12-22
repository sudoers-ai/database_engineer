**Dica 2: o que fazer.** Crie um banco só para a cópia (`createdb`), restaure o dump nele
(`pg_restore -d`) e compare com a produção pelo `id`. O que existe na cópia e não existe na
produção é o que foi apagado.
