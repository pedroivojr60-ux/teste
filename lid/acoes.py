"""Mãos que agem (Fase 4): criar pasta, criar nota, mover/renomear, quarentena e restaurar.

Regras:
- Tudo só dentro das pastas permitidas (maos.caminho_seguro confere o caminho real).
- Nunca sobrescreve: se o destino já existe, recusa.
- Nunca apaga de verdade: "apagar" é mover para a quarentena (dados/quarentena), de onde dá para restaurar.
- validar_*() roda ANTES de perguntar ao Pedro; assim ele só confirma o que dá para fazer.
"""
import json
import secrets
import shutil
import time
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
