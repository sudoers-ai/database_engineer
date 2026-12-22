**Dica 1: onde olhar.** Compare a tabela nos dois nós: `make psql n=primario` e
`make psql n=replica1`. O `id` engana: os dois lados numeraram vendas diferentes com os
mesmos números. A venda se identifica pelo `codigo`.
