"""Memória permanente da Lid (seção 7 do manual), num arquivo SQLite em dados/.

Duas camadas por enquanto:
- fatos: chave → valor, curtos e editáveis ("restaurante favorito" → "Ostradamus");
- conversa: tudo o que foi dito, com data, pesquisável sem acento ("reuniao" acha "reunião").
O arquivo fica fora do git e nunca sai do computador.
"""
import re
import sqlite3
from contextlib import closing
from datetime import datetime
from pathlib import Path

PASTA_DADOS = Path(__file__).resolve().parent.parent / "dados"
ARQUIVO = PASTA_DADOS / "memoria.db"

ESQUEMA = """
CREATE TABLE IF NOT EXISTS fatos (
  id INTEGER PRIMARY KEY,
  chave TEXT NOT NULL UNIQUE,
  valor TEXT NOT NULL,
  origem TEXT,
  criado_em TEXT DEFAULT (datetime('now','localtime')),
  atualizado_em TEXT DEFAULT (datetime('now','localtime'))
);
CREATE TABLE IF NOT EXISTS conversa (
  id INTEGER PRIMARY KEY,
  quando TEXT DEFAULT (datetime('now','localtime')),
  sessao TEXT,
  quem TEXT CHECK (quem IN ('voce','assistente')),
  texto TEXT NOT NULL
);
CREATE VIRTUAL TABLE IF NOT EXISTS conversa_fts USING fts5(
  texto, content='conversa', content_rowid='id',
  tokenize='unicode61 remove_diacritics 2');
CREATE TRIGGER IF NOT EXISTS conversa_ai AFTER INSERT ON conversa BEGIN
  INSERT INTO conversa_fts(rowid, texto) VALUES (new.id, new.texto);
END;
CREATE TRIGGER IF NOT EXISTS conversa_ad AFTER DELETE ON conversa BEGIN
  INSERT INTO conversa_fts(conversa_fts, rowid, texto) VALUES ('delete', old.id, old.texto);
END;
"""

# palavras comuns demais para ajudar na busca
PALAVRAS_VAZIAS = set("""
a o as os um uma uns umas de da do das dos em no na nos nas por para pra pro com sem que
se e ou mas eu tu ele ela nos vos eles elas me te lhe meu minha seu sua isso isto aquilo
esse essa este esta ja nao sim mais muito pouco como quando onde qual quais quem voce
voces lid sobre ser ter foi era sao esta estou tem tenho vai vou fazer pode sabe lembra
""".split())

# o que nunca vira fato, mesmo que o modelo tente guardar
SEGREDO = re.compile(r"sk-[a-z0-9-]{8,}|senha|password|\b\d{3}\.?\d{3}\.?\d{3}-?\d{2}\b|cart[aã]o de cr[eé]dito",
                     re.IGNORECASE)


def conectar(arquivo: Path | None = None) -> sqlite3.Connection:
    arquivo = arquivo or ARQUIVO
    arquivo.parent.mkdir(parents=True, exist_ok=True)
    banco = sqlite3.connect(arquivo)
    banco.row_factory = sqlite3.Row
    banco.executescript(ESQUEMA)
    return banco


def data_curta(quando: str) -> str:
    """'2026-12-14 10:32:00' → '14/12/2026'."""
    return datetime.strptime(quando[:10], "%Y-%m-%d").strftime("%d/%m/%Y")


# ---------- fatos ----------

def lembrar(chave: str, valor: str, substituir: bool = False, arquivo: Path | None = None) -> str:
    chave, valor = chave.strip().lower(), valor.strip()
    if not chave or not valor:
        return "Não guardei: faltou a chave ou o valor."
    if SEGREDO.search(chave) or SEGREDO.search(valor):
        return ("Não guardei: parece senha, chave, CPF ou cartão. A Lid não guarda esse tipo de dado. "
                "Explique isso ao Pedro.")
    with closing(conectar(arquivo)) as banco, banco:
        antigo = banco.execute("SELECT valor, atualizado_em FROM fatos WHERE chave = ?", (chave,)).fetchone()
        if antigo and antigo["valor"] == valor:
            return f"Já estava guardado desde {data_curta(antigo['atualizado_em'])}: {chave} = {valor}."
        if antigo and not substituir:
            return (f"CONTRADIÇÃO: já existe '{chave}' = '{antigo['valor']}' "
                    f"(guardado em {data_curta(antigo['atualizado_em'])}). Nada foi mudado. "
                    f"Pergunte ao Pedro qual vale; se for o novo, chame lembrar de novo com substituir=true.")
        origem = f"conversa de {datetime.now():%d/%m/%Y}"
        banco.execute(
            "INSERT INTO fatos (chave, valor, origem) VALUES (?, ?, ?) "
            "ON CONFLICT(chave) DO UPDATE SET valor=excluded.valor, origem=excluded.origem, "
            "atualizado_em=datetime('now','localtime')",
            (chave, valor, origem))
    if antigo:
        return f"Atualizado: {chave} = {valor} (antes era '{antigo['valor']}')."
    return f"Guardado: {chave} = {valor}."


def esquecer(chave: str, arquivo: Path | None = None) -> str:
    chave = chave.strip().lower()
    with closing(conectar(arquivo)) as banco, banco:
        apagados = banco.execute("DELETE FROM fatos WHERE chave = ?", (chave,)).rowcount
    return f"Esquecido: {chave}." if apagados else f"Não existe fato com a chave '{chave}'."


def fatos(arquivo: Path | None = None) -> list[dict]:
    with closing(conectar(arquivo)) as banco:
        linhas = banco.execute(
            "SELECT chave, valor, origem, criado_em, atualizado_em FROM fatos ORDER BY atualizado_em DESC").fetchall()
    return [dict(l) for l in linhas]


# ---------- conversa ----------

def registrar(sessao: str, quem: str, texto: str, arquivo: Path | None = None) -> None:
    with closing(conectar(arquivo)) as banco, banco:
        banco.execute("INSERT INTO conversa (sessao, quem, texto) VALUES (?, ?, ?)", (sessao, quem, texto))


def _consulta(texto: str) -> str:
    """Transforma uma frase numa busca FTS: as palavras que importam, unidas por OR."""
    palavras = []
    for p in re.findall(r"\w{3,}", texto.lower()):
        if p not in PALAVRAS_VAZIAS and p not in palavras:
            palavras.append(p)
    return " OR ".join(f'"{p}"' for p in palavras[:12])


def buscar(texto: str, limite: int = 5, fora_da_sessao: str | None = None,
           arquivo: Path | None = None) -> list[dict]:
    consulta = _consulta(texto)
    if not consulta:
        return []
    with closing(conectar(arquivo)) as banco:
        linhas = banco.execute(
            "SELECT c.id, c.quando, c.quem, snippet(conversa_fts, 0, '[', ']', '…', 12) AS trecho "
            "FROM conversa_fts JOIN conversa c ON c.id = conversa_fts.rowid "
            "WHERE conversa_fts MATCH ? AND (? IS NULL OR c.sessao IS NOT ?) "
            "ORDER BY rank LIMIT ?",
            (consulta, fora_da_sessao, fora_da_sessao, limite)).fetchall()
    return [dict(l) for l in linhas]


def apagar_periodo(de: str, ate: str, arquivo: Path | None = None) -> int:
    """Apaga as conversas entre duas datas (AAAA-MM-DD, inclusive). Só a pessoa chama isso, pela tela."""
    with closing(conectar(arquivo)) as banco, banco:
        return banco.execute("DELETE FROM conversa WHERE date(quando) BETWEEN date(?) AND date(?)",
                             (de, ate)).rowcount


def exportar(arquivo: Path | None = None) -> dict:
    with closing(conectar(arquivo)) as banco:
        conversas = banco.execute("SELECT quando, quem, texto FROM conversa ORDER BY id").fetchall()
    return {"exportado_em": f"{datetime.now():%Y-%m-%d %H:%M:%S}", "fatos": fatos(arquivo),
            "conversa": [dict(l) for l in conversas]}


# ---------- o que vai para o modelo ----------

def contexto(texto: str, sessao: str, arquivo: Path | None = None) -> str:
    """Bloco de lembranças que acompanha cada mensagem do Pedro."""
    linhas = [f"HOJE: {datetime.now():%d/%m/%Y %H:%M}"]
    lista = fatos(arquivo)[:100]
    if lista:
        linhas.append("FATOS GUARDADOS:")
        linhas += [f"- {f['chave']}: {f['valor']} (guardado em {data_curta(f['atualizado_em'])})" for f in lista]
    else:
        linhas.append("FATOS GUARDADOS: nenhum ainda.")
    trechos = buscar(texto, fora_da_sessao=sessao, arquivo=arquivo)
    if trechos:
        linhas.append("TRECHOS DE CONVERSAS ANTERIORES (os mais parecidos com a mensagem):")
        for t in trechos:
            quem = "Pedro" if t["quem"] == "voce" else "Lid"
            linhas.append(f"- {data_curta(t['quando'])}, {quem}: {t['trecho']}")
    return "<memoria>\n" + "\n".join(linhas) + "\n</memoria>"
