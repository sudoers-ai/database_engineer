# As vendas não confirmam

**De:** Carla, de Atendimento

> Desde cedo o cliente clica em comprar e a tela fica girando. O banco está no ar e as
> réplicas também. A diretoria não abre mão de uma regra: **venda confirmada tem de
> existir em pelo menos duas máquinas**. E a loja não pode parar de novo só porque
> **uma** réplica caiu.

**Está resolvido quando:** as vendas confirmam, o cluster continua síncrono e a loja
segue vendendo com qualquer uma das duas réplicas desligada.

## Como resolver

1. Olhe o cluster: `make status` e `make psql n=primario`
2. Descubra o que as vendas estão esperando.
3. Corrija a configuração do primário.
4. Confira: `make conferir c=p2`

Para provar o último item, a conferência **desliga uma réplica de cada vez** e a religa em
seguida.
