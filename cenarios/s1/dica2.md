**Dica 2: o que fazer.** Restaure o backup do chamado no `restauracao` e recupere até
**antes** daquela transação: `recovery_target_xid` com `recovery_target_inclusive = off`,
`restore_command` apontando para `/backup/wal` e `archive_mode = 'off'` (seção 4.7). Lá você
terá os valores de antes do erro.
