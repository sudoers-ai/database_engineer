**Dica 2: o que está errado.** São dois problemas, um atrás do outro. A replicação lógica não
leva a mudança de estrutura (DDL): o que mudou na tabela da produção precisa existir no destino.
E alguém gravou direto no destino linhas com `id` que a produção também usou.
