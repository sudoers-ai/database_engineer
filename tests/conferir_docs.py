# -*- coding: utf-8 -*-
"""
Confere se a documentacao esta coerente com o repositorio.

Ferramenta de quem MANTEM o repositorio. Roda sem banco e sem Docker:

    python3 tests/conferir_docs.py

O que e conferido:
  1. todo link relativo e toda imagem citada nos .md existe no repositorio
     (e toda ancora #secao aponta para um titulo que existe);
  2. todo `make <alvo>` citado nos .md existe no Makefile;
  3. todo `make conferir e=N` citado tem a sua etapa no scripts/etapas.sh;
  4. toda etapa da trilha (etapas/NN_*) esta no tests/seguir_trilha.py;
  5. o `make conferir e=N` termina com a linha do resultado (e ela que a
     Jornada mostra ao aluno). Roda com um docker falso: nada sobe;
  6. os 9 chamados estao completos, as imagens sao fixas e a familia esta em
     liga.versao.
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unicodedata
from urllib.parse import unquote

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
V, R, F = "\033[92m", "\033[91m", "\033[0m"
erros = []


def ler(caminho):
    with open(os.path.join(RAIZ, caminho), encoding="utf-8") as fh:
        return fh.read()


def arquivos_md():
    for pasta, subpastas, arquivos in os.walk(RAIZ):
        subpastas[:] = [s for s in subpastas if not s.startswith(".") and s != "entregas"]
        for a in arquivos:
            if a.endswith(".md"):
                yield os.path.relpath(os.path.join(pasta, a), RAIZ)


def ancora(titulo):
    """Mesma regra do GitHub: minusculas, sem pontuacao, espacos viram '-'."""
    t = titulo.strip().lower()
    t = "".join(c for c in t if c.isalnum() or c in " -_" or unicodedata.category(c).startswith("L"))
    return t.replace(" ", "-")


def ancoras_de(md):
    texto = ler(md)
    texto = re.sub(r"```.*?```", "", texto, flags=re.S)
    return {ancora(re.sub(r"[`*]", "", t)) for t in re.findall(r"^#+\s+(.*)$", texto, re.M)}


def conferir_links():
    n = 0
    for md in arquivos_md():
        texto = re.sub(r"```.*?```", "", ler(md), flags=re.S)
        for alvo in re.findall(r"\]\(([^)\s]+)\)", texto):
            if re.match(r"^(https?:|mailto:)", alvo):
                continue
            n += 1
            caminho, _, secao = unquote(alvo).partition("#")
            destino = os.path.normpath(os.path.join(os.path.dirname(md), caminho)) if caminho else md
            if not os.path.exists(os.path.join(RAIZ, destino)):
                erros.append("%s: link quebrado -> %s" % (md, alvo))
            elif secao and destino.endswith(".md") and secao not in ancoras_de(destino):
                erros.append("%s: âncora inexistente -> %s" % (md, alvo))
    return n


def conferir_make():
    alvos = set(re.findall(r"^([a-zA-Z0-9_-]+):", ler("Makefile"), re.M))
    casos = set(re.findall(r"^etapa_(\d+)\(\)", ler("scripts/etapas.sh"), re.M))
    n = 0
    for md in arquivos_md():
        for alvo in re.findall(r"\bmake ([a-z][a-z0-9_-]*)", ler(md)):
            if alvo in ("is", "the", "sure", "git"):  # "apt install make git" etc.
                continue
            n += 1
            if alvo not in alvos:
                erros.append("%s: `make %s` não existe no Makefile" % (md, alvo))
        for e in re.findall(r"make conferir e=(\d+)", ler(md)):
            if e not in casos:
                erros.append("%s: `make conferir e=%s` sem a etapa_%s no scripts/etapas.sh" % (md, e, e))
    return n


def conferir_trilha():
    trilha = ler("tests/seguir_trilha.py")
    for etapa in sorted(os.listdir(os.path.join(RAIZ, "etapas"))):
        if "etapas/%s/README.md" % etapa not in trilha:
            erros.append("tests/seguir_trilha.py: falta a etapa %s na TRILHA" % etapa)


# docker falso: responde so o que o make conferir pergunta, sem subir nada
DOCKER_FALSO = r"""#!/bin/sh
#   DOCKER_FALSO=desligado  o Docker nao responde
#   DOCKER_FALSO=vazio      os containers estao ligados, mas nenhum no tem dados
#   DOCKER_FALSO=pronto     tudo responde, e toda consulta devolve 't'
[ "$DOCKER_FALSO" = desligado ] && exit 1
case "$1" in
  info) exit 0 ;;
  inspect) echo running; exit 0 ;;
  exec) [ "$DOCKER_FALSO" = pronto ] || exit 1
        case " $* " in *" psql "*) echo t ;; esac
        exit 0 ;;
esac
exit 1
"""

# (docker falso, e=, passa?, como a ultima linha comeca)
SAIDAS = [
    ("vazio", "2", False, "❌ Etapa 2:"),
    ("pronto", "0", True, "✅ Etapa 0 conferida."),
    ("desligado", "2", False, "❌ O Docker não está respondendo"),
    ("pronto", "x", False, "uso: make conferir e=N"),
]


def ultima_linha(saida):
    """A linha que a Jornada mostra: a ultima nao vazia, sem cores e sem o aviso do make."""
    linhas = [l.strip() for l in re.sub(r"\x1b\[[0-9;]*m", "", saida).splitlines()]
    linhas = [l for l in linhas if l and not re.match(r"make(\[\d+\])?: (\*\*\*|Entering|Leaving)", l)]
    return linhas[-1] if linhas else ""


def conferir_ultima_linha():
    with tempfile.TemporaryDirectory() as pasta:
        with open(os.path.join(pasta, "docker"), "w") as fh:
            fh.write(DOCKER_FALSO)
        os.chmod(os.path.join(pasta, "docker"), 0o755)
        for modo, e, passa, esperado in SAIDAS:
            env = dict(os.environ, PATH=pasta + os.pathsep + os.environ.get("PATH", ""), DOCKER_FALSO=modo)
            proc = subprocess.run(["make", "--no-print-directory", "conferir", "e=" + e], cwd=RAIZ, env=env,
                                  stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                  text=True, timeout=120)
            ultima = ultima_linha(proc.stdout)
            if (proc.returncode == 0) != passa:
                erros.append("make conferir e=%s (docker %s): deveria %s, mas saiu com %d"
                             % (e, modo, "passar" if passa else "falhar", proc.returncode))
            if not ultima.startswith(esperado):
                erros.append("make conferir e=%s (docker %s): a última linha deveria começar com %r, mas é %r"
                             % (e, modo, esperado, ultima))
    return len(SAIDAS)


def conferir_chamados():
    """Os 9 chamados completos, os textos sem a palavra antiga e as imagens fixas."""
    for c in ["%s%d" % (n, i) for n in "jps" for i in (1, 2, 3)]:
        for a in ("chamado.md", "dica1.md", "dica2.md", "dica3.md", "abrir.sh", "desfazer.sh", "conferir.sh"):
            if not os.path.isfile(os.path.join(RAIZ, "cenarios", c, a)):
                erros.append("cenarios/%s: falta %s" % (c, a))
        md = "cenarios/%s/chamado.md" % c
        if os.path.isfile(os.path.join(RAIZ, md)):
            texto = ler(md)
            if not (texto.startswith("# ") and "**De:**" in texto and "**Está resolvido quando:**" in texto):
                erros.append("%s: falta o título, o **De:** ou o **Está resolvido quando:**" % md)
    for md in arquivos_md():
        if re.search(r"\bmoed[a]s?\b", ler(md), re.I):
            erros.append("%s: usa a palavra antiga (o nome é «tokens de conhecimento»)" % md)
    for imagem in re.findall(r"^\s*image:\s*(\S+)", ler("docker-compose.yml"), re.M):
        if not re.match(r"^postgres:1[78]$", imagem):
            erros.append("docker-compose.yml: imagem fora do combinado (postgres:17 ou postgres:18): %s" % imagem)
    versao = ler("liga.versao") if os.path.isfile(os.path.join(RAIZ, "liga.versao")) else ""
    if not re.search(r"^FAMILIA=\d{4}\.\d+$", versao, re.M):
        erros.append("liga.versao: falta a linha FAMILIA=AAAA.N")


def conferir_sem_atalho_da_etapa5():
    """A etapa 5 vale tokens e este repositório é público: nada aqui faz a etapa pelo aluno."""
    if re.search(r"^gabarito[\w-]*:", ler("Makefile"), re.M):
        erros.append("Makefile: tem alvo de gabarito (a solução fica fora do repositório público)")
    for pasta, subpastas, arquivos in os.walk(RAIZ):
        subpastas[:] = [s for s in subpastas if s not in (".git", ".cenarios", "chamados", "entregas", "tests")]
        for a in arquivos:
            caminho = os.path.relpath(os.path.join(pasta, a), RAIZ)
            if a.endswith(".pyc") or a in (".env", ".git"):
                continue
            with open(os.path.join(pasta, a), encoding="utf-8", errors="replace") as fh:
                texto = fh.read()
            if "gabarito" in a.lower() or re.search(r"gabarito[-_]replicas|make gabarito", texto, re.I):
                erros.append("%s: tem ou cita o atalho que faz a etapa 5" % caminho)
            if a.endswith(".sh") and "CREATE ROLE replicador" in texto:
                erros.append("%s: script que cria o usuário da etapa 5 pelo aluno" % caminho)


# docker falso das conferências de regra: cluster no ar, consultas respondidas pelo texto
DOCKER_ETAPA4 = r"""#!/bin/sh
case "$1" in info) exit 0 ;; inspect) echo running; exit 0 ;; esac
case "$*" in
  *" psql "*) case "$*" in
      *chamados.contratos*) echo t ;;
      *timeline_id*) echo "$TIMELINE" ;;
      *dbe_restauracao*) echo f ;;
      *) echo t ;;
    esac ;;
esac
exit 0
"""


def rodar_em_copia(docker_falso, comando, variaveis, preparar=()):
    """Roda o comando numa cópia descartável do repositório, com um docker falso.
    Devolve (código de saída, saída, o que o docker falso anotou em $ANOTACOES)."""
    with tempfile.TemporaryDirectory() as tmp:
        repo = os.path.join(tmp, "repo")
        shutil.copytree(RAIZ, repo, ignore=shutil.ignore_patterns(".git", ".cenarios", "chamados", "entregas"))
        with open(os.path.join(tmp, "docker"), "w") as fh:
            fh.write(docker_falso)
        os.chmod(os.path.join(tmp, "docker"), 0o755)
        for caminho in preparar:
            os.makedirs(os.path.dirname(os.path.join(repo, caminho)), exist_ok=True)
            open(os.path.join(repo, caminho), "w").close()
        anotacoes = os.path.join(tmp, "anotacoes")
        env = dict(os.environ, PATH=tmp + os.pathsep + os.environ.get("PATH", ""), ANOTACOES=anotacoes, **variaveis)
        proc = subprocess.run(comando, cwd=repo, env=env, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT, text=True, timeout=120)
        anotado = ""
        if os.path.exists(anotacoes):
            with open(anotacoes) as fh:
                anotado = fh.read()
        return proc.returncode, proc.stdout, anotado


def conferir_atalho_do_s1_na_etapa4():
    """Uma chamados.contratos no restauracao só vale pela etapa 4 se o s1 foi mesmo aberto ou resolvido,
    e com o nó já numa timeline nova."""
    casos = [  # (o caso, arquivos em .cenarios, timeline do restauracao, o atalho vale?)
        ("tabela criada à mão, sem o s1", (), "2", False),
        ("s1 resolvido", (".cenarios/s1.resolvido",), "2", True),
        ("s1 aberto", (".cenarios/s1.aberto",), "3", True),
        ("s1 aberto e desfeito", (".cenarios/s1.historico",), "2", True),
        ("s1 aberto, restauracao sem recuperação", (".cenarios/s1.aberto",), "1", False),
    ]
    for caso, arquivos, timeline, vale in casos:
        _, saida, _ = rodar_em_copia(DOCKER_ETAPA4, ["bash", "scripts/conferir.sh", "4"],
                                     {"TIMELINE": timeline}, arquivos)
        if ("reaproveitado no chamado s1" in saida) != vale:
            erros.append("make conferir e=4 (%s): o atalho do s1 %s" % (caso, "deveria valer" if vale else "não pode valer"))
    if '"$ESTADO/s1.historico"' not in ler("cenarios/s1/abrir.sh"):
        erros.append("cenarios/s1/abrir.sh: não deixa o rastro de que o s1 foi aberto (s1.historico)")


# docker falso do s2: tudo responde bem, menos o que o caso manda dar errado
DOCKER_S2 = r"""#!/bin/sh
case "$1" in info) exit 0 ;; inspect) echo running; exit 0 ;; esac
case "$*" in
  *" psql "*) case "$*" in
      *"ALTER SYSTEM SET archive_mode"*) exit "$ALTER_SAI" ;;
      *"SHOW archive_mode"*) echo "$ARQUIVAMENTO" ;;
      *pg_promote*) echo promovida >> "$ANOTACOES" ;;
      *"count(*) FROM pg_replication_slots"*) echo 1 ;;
      *"SELECT pg_is_in_recovery()") echo f ;;
      *) echo t ;;
    esac ;;
esac
exit 0
"""


def conferir_promocao_do_s2():
    """O s2 só promove a replica1 com o arquivamento dela desligado: senão ela grava no WAL da produção."""
    casos = [  # (o caso, saída do ALTER SYSTEM, archive_mode depois do restart, promove?)
        ("tudo certo", "0", "off", True),
        ("o ALTER SYSTEM falha", "1", "off", False),
        ("a replica1 volta arquivando", "0", "on", False),
    ]
    for caso, sai, arquivamento, promove in casos:
        rc, _, anotado = rodar_em_copia(DOCKER_S2, ["bash", "scripts/cenario.sh", "abrir", "s2"],
                                        {"ALTER_SAI": sai, "ARQUIVAMENTO": arquivamento})
        if ("promovida" in anotado) != promove or (rc == 0) != promove:
            erros.append("make cenario c=s2 (%s): %s" % (caso, "deveria abrir" if promove else "não pode promover a replica1"))


# docker falso da etapa 1: a teste_wal não existe, o usuário replicador existe e a loja vendeu.
# ETAPA5 diz se o primario tem a teste_replicacao (5.3); REPLICAS, o estado dos containers das
# réplicas ("" = não existem); DADOS, se elas têm dados
DOCKER_ETAPA1 = r"""#!/bin/sh
case "$1" in
  info) exit 0 ;;
  inspect) case "$*" in *replica*) echo "$REPLICAS" ;; *) echo running ;; esac; exit 0 ;;
  cp) [ -n "$DADOS" ]; exit ;;
esac
case "$*" in
  *" psql "*) case "$*" in
      *to_regclass*teste_replicacao*) echo "$ETAPA5" ;;
      *to_regclass*) echo t ;;
      *"FROM teste_wal"*) exit 1 ;;
      *"max(id)"*) echo 102000 ;;
      *) echo t ;;
    esac ;;
  *"test -s"*) [ -n "$DADOS" ]; exit ;;
esac
exit 0
"""


def conferir_atalho_da_etapa1():
    """Sem a teste_wal, a etapa 1 só passa com o que a etapa 5 deixa no primario (o usuário
    replicador e a teste_replicacao). As réplicas não contam: o curso as desliga, esvazia e refaz.
    Criar o usuário replicador e vender não faz a etapa."""
    casos = [  # (o caso, teste_replicacao?, containers das réplicas, têm dados?, passa?)
        ("só o usuário replicador e o make carga", "f", "running", "", False),
        ("etapa 5 feita", "t", "running", "sim", True),
        ("etapa 5 feita, réplicas desligadas", "t", "exited", "sim", True),
        ("etapa 5 feita, réplica esvaziada (make zerar)", "t", "running", "", True),
        ("etapa 5 feita, sem os containers das réplicas", "t", "", "", True),
    ]
    for caso, etapa5, containers, dados, passa in casos:
        rc, saida, _ = rodar_em_copia(DOCKER_ETAPA1, ["bash", "scripts/conferir.sh", "1"],
                                      {"ETAPA5": etapa5, "REPLICAS": containers, "DADOS": dados})
        if (rc == 0) != passa:
            erros.append("make conferir e=1 (%s): deveria %s" % (caso, "passar" if passa else "reprovar"))
        elif passa and ("make ligar" in saida or "seção 1.4: CREATE TABLE" in saida):
            erros.append("make conferir e=1 (%s): manda o aluno refazer ou ligar o que o roteiro desfez" % caso)


def main():
    nl = conferir_links()
    conferir_chamados()
    conferir_sem_atalho_da_etapa5()
    conferir_atalho_do_s1_na_etapa4()
    conferir_promocao_do_s2()
    conferir_atalho_da_etapa1()
    nm = conferir_make()
    conferir_trilha()
    ns = conferir_ultima_linha()
    if erros:
        print("%s❌ %d problema(s):%s" % (R, len(erros), F))
        for e in erros:
            print("   " + e)
        return 1
    print("%s✅ documentação coerente: %d links e %d comandos make conferidos; %d saídas do make conferir.%s"
          % (V, nl, nm, ns, F))
    return 0


if __name__ == "__main__":
    sys.exit(main())
