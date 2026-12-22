**Dica 3: como resolver.** Peça **uma** confirmação entre as **duas** réplicas:
`ALTER SYSTEM SET synchronous_standby_names = 'ANY 1 (replica1, replica2)';` e
`SELECT pg_reload_conf();`. Não apague a regra nem rebaixe o `synchronous_commit`: a venda
passaria a confirmar só no primário.
