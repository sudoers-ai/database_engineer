**Dica 3: como resolver.** Depois de recuperar (e promover) o `restauracao`, leve para o
`primario` só `id` e `mensalidade` (`\copy` para um CSV em `/backup`, depois `\copy` para uma
tabela temporária) e atualize apenas os contratos que **ainda** estão com R$ 9,90:
`UPDATE chamados.contratos c SET mensalidade = a.mensalidade FROM antes a WHERE a.id = c.id AND c.mensalidade = 9.90;`.
Quem recebeu upgrade depois do erro já não está com 9,90 e fica como está.
