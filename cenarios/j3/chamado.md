# O disco do banco só cresce

**De:** Mariana, de Plataforma

> O alerta de disco do `primario` tocou: a pasta do WAL não para de guardar arquivos.
> Ninguém fez carga grande de propósito. Ache o que está segurando o WAL, libere, e
> ponha um **teto** para isso não derrubar o servidor de novo. As duas réplicas não
> podem perder a proteção delas.

**Está resolvido quando:** nada esquecido segura o WAL, as duas réplicas continuam
ligadas com os slots delas, e o primário tem um limite (de pelo menos 256 MB) para o
quanto um slot pode reter.

## Como resolver

1. Olhe o cluster: `make status` e `make psql n=primario`
2. Descubra quem está segurando o WAL.
3. Resolva sem reiniciar o servidor.
4. Confira: `make conferir c=j3`
