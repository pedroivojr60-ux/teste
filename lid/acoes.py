"""Mãos que agem (Fase 4): criar pasta, criar nota, mover/renomear, quarentena e restaurar.

Regras:
- Tudo só dentro das pastas permitidas (maos.caminho_seguro confere o caminho real).
- Nunca sobrescreve: se o destino já existe, recusa.
- Nunca apaga de verdade: "apagar" é mover para a quarentena (dados/quarentena), de onde dá para restaurar.
- validar_*() roda ANTES de perguntar ao Pedro; assim ele só confirma o que dá para fazer.
"""
import json
import os
import subprocess
import secrets
import shutil
import sys
import time
import unicodedata
from pathlib import Path

from lid import gate, maos, memoria

EXTENSOES_NOTA = {".txt", ".md"}
LIMITE_NOTA = 100_000      # caracteres


class AcaoInvalida(Exception):
    pass


def _pasta_quarentena() -> Path:
    return memoria.PASTA_DADOS / "quarentena"


# pastas que o Windows cria na sua pasta de usuário (o nome de verdade é em inglês, mesmo com o
# Windows em português): a Lid mexe DENTRO delas, mas nunca move nem manda a pasta inteira para a quarentena
PASTAS_ESPECIAIS = {"desktop", "documents", "downloads", "pictures", "videos", "music", "onedrive",
                    "favorites", "contacts", "links", "saved games", "searches", "3d objects"}


def _nao_e_raiz(caminho: Path) -> None:
    if caminho in maos.pastas_permitidas():
        raise AcaoInvalida(f"'{caminho}' é uma das pastas liberadas inteira. A Lid não mexe nela como um todo.")
    if caminho == Path.home().resolve() or (caminho.parent == Path(caminho.anchor) and caminho.is_dir()):
        raise AcaoInvalida(f"'{caminho}' é uma pasta principal do disco (como Windows, Usuários ou "
                           "Arquivos de Programas). A Lid mexe dentro dela, mas não move nem tira ela do lugar.")
    if caminho.parent == Path.home().resolve() and caminho.name.lower() in PASTAS_ESPECIAIS:
        raise AcaoInvalida(f"'{caminho}' é uma pasta especial do Windows. A Lid mexe dentro dela, "
                           "mas não move nem tira ela do lugar.")


def _destino_livre(destino: Path) -> None:
    if destino.exists():
        raise AcaoInvalida(f"Já existe '{destino}'. A Lid não sobrescreve nada: escolha outro nome.")


# ---------- criar pasta ----------

def validar_criar_pasta(caminho: str) -> None:
    _destino_livre(maos.caminho_seguro(caminho))


def criar_pasta(caminho: str) -> str:
    alvo = maos.caminho_seguro(caminho)
    _destino_livre(alvo)
    alvo.mkdir(parents=True)
    if not alvo.is_dir():                      # confere o resultado, não só a ausência de erro
        raise AcaoInvalida("a pasta não apareceu depois de criada")
    return f"Pasta criada: {alvo}"


# ---------- criar nota ----------

def validar_criar_nota(caminho: str, texto: str) -> None:
    alvo = maos.caminho_seguro(caminho)
    if alvo.suffix.lower() not in EXTENSOES_NOTA:
        raise AcaoInvalida("A Lid só cria notas de texto (.txt ou .md).")
    if len(texto) > LIMITE_NOTA:
        raise AcaoInvalida("Texto grande demais para uma nota (máximo 100 mil caracteres).")
    _destino_livre(alvo)
    if not alvo.parent.is_dir():
        raise AcaoInvalida(f"A pasta '{alvo.parent}' não existe. Crie a pasta antes.")


def criar_nota(caminho: str, texto: str) -> str:
    validar_criar_nota(caminho, texto)
    alvo = maos.caminho_seguro(caminho)
    with alvo.open("x", encoding="utf-8") as f:       # "x": falha se o arquivo aparecer no meio tempo
        f.write(texto)
    if alvo.read_text(encoding="utf-8") != texto:
        raise AcaoInvalida("a nota foi criada, mas o conteúdo não confere")
    return f"Nota criada: {alvo} ({len(texto)} caracteres)"


def frase_criar_nota(caminho: str, texto: str) -> str:
    previa = texto if len(texto) <= 120 else texto[:120] + "…"
    return f"Criar a nota '{maos.caminho_seguro(caminho)}' com o texto: \"{previa}\""


# ---------- mover / renomear ----------

def _origem_destino(origem: str, destino: str) -> tuple[Path, Path]:
    de = maos.caminho_seguro(origem)
    if not de.exists():
        raise AcaoInvalida(f"Não achei '{de}'.")
    _nao_e_raiz(de)
    para = maos.caminho_seguro(destino)
    if para.is_dir():                          # mover PARA DENTRO de uma pasta existente
        para = maos.caminho_seguro(str(para / de.name))
    if para == de or para.is_relative_to(de):
        raise AcaoInvalida("Não dá para mover uma pasta para dentro dela mesma.")
    _destino_livre(para)
    if not para.parent.is_dir():
        raise AcaoInvalida(f"A pasta '{para.parent}' não existe. Crie a pasta antes.")
    return de, para


def validar_mover(origem: str, destino: str) -> None:
    _origem_destino(origem, destino)


def mover(origem: str, destino: str) -> str:
    de, para = _origem_destino(origem, destino)
    shutil.move(str(de), str(para))
    if de.exists() or not para.exists():
        raise AcaoInvalida("o movimento não terminou como esperado; confira as duas pastas")
    return f"Movido: {de} → {para}"


def frase_mover(origem: str, destino: str) -> str:
    de, para = _origem_destino(origem, destino)
    verbo = "Renomear" if de.parent == para.parent else "Mover"
    return f"{verbo} '{de}' para '{para}'"


# ---------- quarentena (o "apagar" da Lid) ----------

def validar_quarentena(caminho: str) -> None:
    alvo = maos.caminho_seguro(caminho)
    if not alvo.exists():
        raise AcaoInvalida(f"Não achei '{alvo}'.")
    _nao_e_raiz(alvo)


def _tamanho_total(caminho: Path) -> int:
    if caminho.is_file():
        return caminho.stat().st_size
    total = 0
    for item in caminho.rglob("*"):
        gate.checar_parada()
        if item.is_file():
            total += item.stat().st_size
    return total


def frase_quarentena(caminho: str) -> str:
    alvo = maos.caminho_seguro(caminho)
    tipo = "a pasta" if alvo.is_dir() else "o arquivo"
    return (f"Tirar {tipo} '{alvo}' ({maos._tamanho(_tamanho_total(alvo))}) do lugar e guardar na quarentena "
            f"(dá para restaurar depois)")


def quarentena(caminho: str) -> str:
    validar_quarentena(caminho)
    alvo = maos.caminho_seguro(caminho)
    ident = time.strftime("%Y%m%d-%H%M%S-") + secrets.token_hex(2)
    caixa = _pasta_quarentena() / ident
    caixa.mkdir(parents=True)
    (caixa / "origem.json").write_text(json.dumps(
        {"origem": str(alvo), "quando": time.strftime("%Y-%m-%d %H:%M:%S"), "nome": alvo.name},
        ensure_ascii=False), encoding="utf-8")
    shutil.move(str(alvo), str(caixa / "item"))
    if alvo.exists() or not (caixa / "item").exists():
        raise AcaoInvalida("não consegui tirar do lugar; nada foi perdido, confira a pasta")
    return f"Na quarentena (código {ident}): {alvo}. Para desfazer, peça para restaurar {ident}."


def listar_quarentena() -> list[dict]:
    itens = []
    pasta = _pasta_quarentena()
    if not pasta.is_dir():
        return itens
    for caixa in sorted(pasta.iterdir(), reverse=True):
        try:
            dados = json.loads((caixa / "origem.json").read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError):
            continue
        if (caixa / "item").exists():
            itens.append({"id": caixa.name, **dados})
    return itens


def ver_quarentena() -> str:
    itens = listar_quarentena()
    if not itens:
        return "A quarentena está vazia."
    return "\n".join(f"- {i['id']}: {i['origem']} (guardado em {i['quando']})" for i in itens)


def _caixa(ident: str) -> tuple[Path, dict]:
    if not ident or "/" in ident or "\\" in ident or ident.startswith("."):
        raise AcaoInvalida("Código de quarentena inválido.")
    caixa = _pasta_quarentena() / ident
    try:
        dados = json.loads((caixa / "origem.json").read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        raise AcaoInvalida(f"Não achei '{ident}' na quarentena.") from None
    if not (caixa / "item").exists():
        raise AcaoInvalida(f"'{ident}' já foi restaurado.")
    return caixa, dados


def validar_restaurar(id: str) -> None:
    _, dados = _caixa(id)
    origem = maos.caminho_seguro(dados["origem"])   # a pasta ainda precisa estar liberada
    _destino_livre(origem)
    if not origem.parent.is_dir():
        raise AcaoInvalida(f"A pasta de origem '{origem.parent}' não existe mais.")


def frase_restaurar(id: str) -> str:
    _, dados = _caixa(id)
    return f"Devolver '{dados['nome']}' da quarentena para '{dados['origem']}'"


def restaurar(id: str) -> str:
    validar_restaurar(id)
    caixa, dados = _caixa(id)
    origem = maos.caminho_seguro(dados["origem"])
    shutil.move(str(caixa / "item"), str(origem))
    if not origem.exists():
        raise AcaoInvalida("não consegui devolver; o item continua na quarentena")
    (caixa / "restaurado.txt").write_text(time.strftime("%Y-%m-%d %H:%M:%S"), encoding="utf-8")
    return f"Restaurado: {origem}"


# ---------- abrir arquivos e programas ----------

# abrir um destes é RODAR um programa: arquivo assim a Lid não abre (programas, só pela lista do menu Iniciar)
EXTENSOES_EXECUTAVEIS = {".exe", ".bat", ".cmd", ".com", ".msi", ".msix", ".ps1", ".psm1", ".vbs", ".vbe",
                         ".js", ".jse", ".wsf", ".wsh", ".hta", ".scr", ".pif", ".lnk", ".url", ".reg",
                         ".jar", ".cpl", ".appx", ".appref-ms", ".dll", ".sys", ".inf", ".application"}

# programas que dão poder demais (terminal, registro, ferramentas de administrador): fora da lista
PROGRAMAS_BLOQUEADOS = ("powershell", "prompt de comando", "command prompt", "cmd", "terminal", "regedit",
                        "editor do registro", "registry editor", "executar", "run", "ferramentas do windows",
                        "windows tools", "ferramentas administrativas", "administrative tools", "gpedit",
                        "política de grupo", "group policy", "serviços", "services", "agendador de tarefas",
                        "task scheduler", "gerenciamento do computador", "computer management", "uninstall",
                        "desinstalar", "recovery", "recuperação", "bash", "wsl", "ubuntu", "git bash", "python")


def _abrir(alvo: str) -> None:
    """Abre com o programa padrão do Windows (como dar dois cliques)."""
    if sys.platform == "win32":
        os.startfile(alvo)                   # noqa: S606 - alvo já foi conferido
    else:
        subprocess.Popen(["xdg-open", alvo], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def _sem_acento(texto: str) -> str:
    return "".join(c for c in unicodedata.normalize("NFD", texto.lower()) if unicodedata.category(c) != "Mn")


def validar_abrir_arquivo(caminho: str) -> None:
    alvo = maos.caminho_seguro(caminho)
    if not alvo.exists():
        raise AcaoInvalida(f"Não achei '{alvo}'.")
    if alvo.is_file() and alvo.suffix.lower() in EXTENSOES_EXECUTAVEIS:
        raise AcaoInvalida(f"'{alvo.name}' é um programa ou atalho. A Lid não roda arquivos assim; "
                           "para programas, ela usa a lista do menu Iniciar.")


def abrir_arquivo(caminho: str) -> str:
    validar_abrir_arquivo(caminho)
    alvo = maos.caminho_seguro(caminho)
    _abrir(str(alvo))
    return f"Abri: {alvo}"


def frase_abrir_arquivo(caminho: str) -> str:
    alvo = maos.caminho_seguro(caminho)
    return f"Abrir {'a pasta' if alvo.is_dir() else 'o arquivo'} '{alvo}'"


_PROGRAMAS: list[dict] | None = None


def _ler_menu_iniciar() -> list[dict]:
    """Os programas do menu Iniciar (os instalados e os da Microsoft Store), pelo próprio Windows."""
    if sys.platform != "win32":
        return []
    comando = ["powershell", "-NoProfile", "-NonInteractive", "-Command",
               "[Console]::OutputEncoding=[Text.Encoding]::UTF8; Get-StartApps | ConvertTo-Json -Compress"]
    r = subprocess.run(comando, capture_output=True, timeout=30,
                       creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    dados = json.loads(r.stdout.decode("utf-8-sig", errors="replace").strip() or "[]")
    if isinstance(dados, dict):
        dados = [dados]
    return [{"nome": d["Name"], "id": d["AppID"]} for d in dados if d.get("Name") and d.get("AppID")]


def _bloqueado(nome: str) -> bool:
    nome = _sem_acento(nome)
    palavras = nome.replace("-", " ").replace("(", " ").replace(")", " ").split()
    for b in map(_sem_acento, PROGRAMAS_BLOQUEADOS):
        if (" " in b and b in nome) or b in palavras:
            return True
    return False


def programas() -> list[dict]:
    global _PROGRAMAS
    if not _PROGRAMAS:                     # lista vazia (erro na leitura) tenta de novo na próxima
        try:
            todos = _ler_menu_iniciar()
        except (OSError, subprocess.SubprocessError, json.JSONDecodeError):
            todos = []
        _PROGRAMAS = [p for p in todos if not _bloqueado(p["nome"])]
    return _PROGRAMAS


def _achar_programa(nome: str) -> dict:
    lista = programas()
    if not lista:
        raise AcaoInvalida("Não consegui ler a lista de programas do menu Iniciar.")
    procurado = _sem_acento(nome.strip())
    exatos = [p for p in lista if _sem_acento(p["nome"]) == procurado]
    if exatos:
        return exatos[0]
    parecidos = [p for p in lista if procurado and procurado in _sem_acento(p["nome"])]
    if len(parecidos) == 1:
        return parecidos[0]
    if len(parecidos) > 1:
        nomes = ", ".join(p["nome"] for p in parecidos[:8])
        raise AcaoInvalida(f"Achei mais de um programa com '{nome}': {nomes}. Qual deles?")
    raise AcaoInvalida(f"Não achei '{nome}' no menu Iniciar (ou ele está na lista de bloqueados).")


def listar_programas(filtro: str = "") -> str:
    lista = programas()
    if filtro:
        lista = [p for p in lista if _sem_acento(filtro) in _sem_acento(p["nome"])]
    if not lista:
        return "Nenhum programa encontrado no menu Iniciar."
    nomes = sorted({p["nome"] for p in lista}, key=str.lower)
    return f"{len(nomes)} programas que a Lid pode abrir:\n" + "\n".join(f"- {n}" for n in nomes[:150])


def validar_abrir_programa(nome: str) -> None:
    _achar_programa(nome)


def frase_abrir_programa(nome: str) -> str:
    return f"Abrir o programa {_achar_programa(nome)['nome']}"


def chave_programa(nome: str) -> str:
    try:
        return _achar_programa(nome)["nome"]
    except AcaoInvalida:
        return nome


def abrir_programa(nome: str) -> str:
    programa = _achar_programa(nome)
    if sys.platform == "win32":
        subprocess.Popen(["explorer.exe", "shell:AppsFolder\\" + programa["id"]],
                         creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    else:
        raise AcaoInvalida("Abrir programas só funciona no Windows.")
    return f"Abri o programa {programa['nome']}"

