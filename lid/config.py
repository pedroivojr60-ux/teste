"""Configuração da Lid, em dados/config.toml (fora do git: atualizar a Lid não apaga suas escolhas)."""
import tomllib
from pathlib import Path

from lid import memoria



class ConfigErrada(Exception):
    pass


def arquivo() -> Path:
    return memoria.PASTA_DADOS / "config.toml"


def _padrao() -> str:
    downloads = Path.home() / "Downloads"
    pasta = downloads if downloads.is_dir() else Path.home()
    return f"""\
# Configuração da Lid. Depois de mudar, feche a janela preta e abra o iniciar.bat de novo.

# Pastas que a Lid pode usar. Fora delas, ela não lê nem mexe em nada.
# Dentro delas, ela lê; e só cria, move ou manda para a quarentena com o seu "sim" na tela.
# Use aspas simples. Exemplo com duas pastas:
# pastas = ['C:\\Users\\Pedro\\Downloads', 'C:\\Users\\Pedro\\Documents']
pastas = ['{pasta}']

# Teto de gasto com a API por dia, em dólares. Passou disso, a Lid para até o dia seguinte.
limite_diario_usd = 0.50
"""


def ler() -> dict:
    caminho = arquivo()
    if not caminho.exists():
        caminho.parent.mkdir(parents=True, exist_ok=True)
        caminho.write_text(_padrao(), encoding="utf-8")
    try:
        with caminho.open("rb") as f:
            dados = tomllib.load(f)
        pastas = dados.get("pastas", [])
        if isinstance(pastas, str):
            pastas = [pastas]
        return {
            "pastas": [Path(p) for p in pastas],
            "limite_diario_usd": float(dados.get("limite_diario_usd", 0.50)),
        }
    except (tomllib.TOMLDecodeError, TypeError, ValueError) as e:
        raise ConfigErrada(f"O arquivo {caminho} tem um erro ({e}). Confira as aspas simples e os colchetes.") from e
