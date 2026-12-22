**Dica 3: como resolver.** No `logico`: `ALTER TABLE chamados.entregas ADD COLUMN transportadora text;`.
Volte ao log: agora é chave duplicada. Apague no `logico` as linhas gravadas à mão (as de
`situacao = 'teste_bi'`): a assinatura tenta de novo sozinha e traz tudo, na ordem. Não use
`ALTER SUBSCRIPTION ... SKIP`: ele pula a transação inteira, e as linhas somem do painel.
