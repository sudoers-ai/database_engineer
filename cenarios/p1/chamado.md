# O alerta do arquivamento não para

**De:** Diego, de Engenharia de Dados

> O monitoramento acusa que o arquivamento do WAL está falhando e o `primario` está
> acumulando segmentos. Sem o arquivo em dia, não há volta no tempo. Faça voltar a
> arquivar **sem perder nenhum segmento** e sem abrir mão da proteção que o arquivo tem.
> Não apague nada: o que você tirar do caminho, guarde dentro de `/backup`, porque
> alguém vai querer investigar.

**Está resolvido quando:** o arquivamento está em dia, todos os segmentos que ficaram
para trás chegaram inteiros ao arquivo e o arquivamento continua recusando sobrescrever
um arquivo diferente.

## Como resolver

1. Veja o que o servidor diz: `make logs n=primario` e `make psql n=primario`
2. Investigue dentro do nó: `make bash n=primario`
3. Conserte a causa, não o sintoma.
4. Confira: `make conferir c=p1`
