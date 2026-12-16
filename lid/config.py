"""Configuração da Lid, em dados/config.toml (fora do git: atualizar a Lid não apaga suas escolhas)."""
import tomllib
from pathlib import Path

from lid import memoria



class ConfigErrada(Exception):
    pass


def arquivo() -> Path:
    return memoria.PASTA_DADOS / "config.toml"


def _padrao() -> str:
    return f"""\
# Configuração da Lid. Depois de mudar, feche a janela preta e abra o iniciar.bat de novo.

# Pastas que a Lid pode usar. Fora delas, ela não lê nem mexe em nada.
# Dentro delas, ela lê; e só cria, move ou manda para a quarentena com o seu "sim" na tela.
# Use aspas simples. Exemplo com duas pastas:
# '*' quer dizer todos os discos (C:, D:…). '~' quer dizer só a sua pasta de usuário.
# Mesmo com tudo liberado, ficam bloqueados o AppData (logins e senhas salvas dos programas),
# arquivos de chaves e senhas, e a pasta da própria Lid.
# Para liberar só algumas, troque por exemplo para:
# pastas = ['~']
# pastas = ['C:\\Users\\Pedro\\Downloads', 'D:\\Fotos']
pastas = ['*']

# Teto de gasto com a API por dia, em dólares. Passou disso, a Lid para até o dia seguinte.
limite_diario_usd = 0.50
"""


def _todos_os_discos() -> list[Path]:
    import psutil
    discos = []
    for parte in psutil.disk_partitions(all=False):
        if "cdrom" in parte.opts or not parte.fstype:
            continue
        raiz = Path(parte.mountpoint)
        if raiz.is_dir():
            discos.append(raiz)
    return discos or [Path(Path.home().anchor or "/")]


def _expandir(pasta: str) -> list[Path]:
    if pasta.strip() == "*":
        return _todos_os_discos()
    return [Path(pasta).expanduser()]           # '~' é a sua pasta de usuário


def _atualizar_padrao_antigo(caminho: Path) -> None:
    """O Pedro pediu para liberar a pasta de usuário (dez/2026). Se o arquivo ainda é o padrão antigo
    (só Downloads, criado pela Lid e nunca editado), troca pelo novo. Se ele já editou, não mexe."""
    texto = caminho.read_text(encoding="utf-8")
    # padrão de dez/2026 ('~', sem edição) → o Pedro pediu tudo liberado: vira '*'
    if "'~' quer dizer a sua pasta de usuário inteira" in texto and "\npastas = ['~']\n" in texto:
        limite = tomllib.loads(texto).get("limite_diario_usd", 0.50)
        caminho.write_text(_padrao().replace("limite_diario_usd = 0.50", f"limite_diario_usd = {limite}"),
                           encoding="utf-8")
        return
    if "Pastas que a Lid pode LER" not in texto:
        return
    downloads = str(Path.home() / "Downloads")
    if f"pastas = ['{downloads}']" not in texto and f"pastas = ['{Path.home()}']" not in texto:
        return
    limite = tomllib.loads(texto).get("limite_diario_usd", 0.50)
    caminho.write_text(_padrao().replace("limite_diario_usd = 0.50", f"limite_diario_usd = {limite}"),
                       encoding="utf-8")


def ler() -> dict:
    caminho = arquivo()
    if caminho.exists():
        try:
            _atualizar_padrao_antigo(caminho)
        except (OSError, tomllib.TOMLDecodeError):
            pass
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
            "pastas": [caminho for p in pastas for caminho in _expandir(p)],
            "limite_diario_usd": float(dados.get("limite_diario_usd", 0.50)),
        }
    except (tomllib.TOMLDecodeError, TypeError, ValueError) as e:
        raise ConfigErrada(f"O arquivo {caminho} tem um erro ({e}). Confira as aspas simples e os colchetes.") from e
