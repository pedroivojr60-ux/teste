"""Mãos da Lid que leem (Fase 3): pastas permitidas, espaço em disco, programas e uso do PC.

Nada aqui muda, move ou apaga arquivos (isso fica em acoes.py). Todo caminho passa por
caminho_seguro() antes de ser lido ou mexido.
"""
import os
import platform
import shutil
import time
from datetime import datetime
from pathlib import Path

import psutil

from lid import config, gate, memoria

# nomes que a Lid nunca lê nem lista, mesmo dentro de uma pasta permitida
PROIBIDOS = {".ssh", ".gnupg", ".aws", ".azure", "id_rsa", "id_ed25519", "login data", "cookies",
             "local state", "web data", ".git-credentials", "credentials", "credentials.json"}
EXTENSOES_PROIBIDAS = {".pem", ".key", ".pfx", ".p12", ".kdbx", ".ppk"}

# pastas do sistema e de dados de programas: bloqueadas mesmo que alguém libere por engano
# (AppData guarda logins e senhas salvas dos navegadores e de outros programas)
PASTAS_DO_SISTEMA = {"appdata", "windows", "program files", "program files (x86)", "programdata",
                     "$recycle.bin", "system volume information", "recovery", "$windows.~bt"}
# arquivos do sistema que ficam soltos na pasta do usuário (o registro do Windows)
PREFIXOS_PROIBIDOS = (".env", "ntuser", "usrclass")

# pastas que costumam ser cache: dá para apagar e o programa recria sozinho
CACHES = {"node_modules", "__pycache__", ".cache", "cache", "temp", "tmp", ".pytest_cache", ".venv",
          ".gradle", ".npm"}

LIMITE_ARQUIVOS = 200_000
LIMITE_SEGUNDOS = 60


# a pasta da própria Lid (código, memória, registro, quarentena): ela nunca lê nem mexe aqui
RAIZ_LID = Path(__file__).resolve().parent.parent


class ForaDaPasta(Exception):
    pass


def _proibido(caminho: Path) -> bool:
    for parte in caminho.parts:
        nome = parte.lower()
        if nome in PROIBIDOS or nome in PASTAS_DO_SISTEMA or nome.startswith(PREFIXOS_PROIBIDOS):
            return True
    return caminho.suffix.lower() in EXTENSOES_PROIBIDAS


def _pastas_de_sistema() -> list[Path]:
    """As pastas de sistema de verdade deste Windows (podem ter outro nome ou estar em outro disco)."""
    pastas = []
    for variavel in ("SystemRoot", "ProgramFiles", "ProgramFiles(x86)", "ProgramData", "APPDATA", "LOCALAPPDATA"):
        valor = os.environ.get(variavel)
        if valor:
            pastas.append(Path(valor).resolve())
    return pastas


def memoria_pasta() -> Path:
    return memoria.PASTA_DADOS.resolve()


def pastas_permitidas() -> list[Path]:
    return [p.resolve() for p in config.ler()["pastas"] if p.is_dir()]


def caminho_seguro(pedido: str = "") -> Path:
    """Resolve o caminho de verdade (sem '..' nem atalhos) e confere se está numa pasta permitida.

    Um caminho relativo é lido a partir da primeira pasta permitida.
    """
    permitidas = pastas_permitidas()
    if not permitidas:
        raise ForaDaPasta("Nenhuma pasta permitida existe. Confira dados/config.toml.")
    bruto = Path(pedido.strip().strip('"')) if pedido and pedido.strip() else Path()
    alvo = (bruto if bruto.is_absolute() else permitidas[0] / bruto).resolve()
    if not any(alvo == p or alvo.is_relative_to(p) for p in permitidas):
        lista = ", ".join(str(p) for p in permitidas)
        raise ForaDaPasta(f"'{alvo}' está fora das pastas permitidas ({lista}). Não li nada.")
    if alvo == RAIZ_LID or alvo.is_relative_to(RAIZ_LID) or alvo.is_relative_to(memoria_pasta()):
        raise ForaDaPasta(f"'{alvo}' é a pasta da própria Lid. Ela não mexe nos próprios arquivos.")
    if (any(parte.lower() in PASTAS_DO_SISTEMA for parte in alvo.parts)
            or any(alvo == p or alvo.is_relative_to(p) for p in _pastas_de_sistema())):
        raise ForaDaPasta(f"'{alvo}' é uma pasta do sistema ou de senhas dos programas. A Lid não mexe aí.")
    if _proibido(alvo):
        raise ForaDaPasta(f"'{alvo}' parece guardar senhas ou chaves. A Lid não lê esse tipo de arquivo.")
    return alvo


def _tamanho(n: float) -> str:
    for unidade in ("B", "KB", "MB", "GB"):
        if n < 1024:
            return f"{n:.0f} {unidade}" if unidade == "B" else f"{n:.1f} {unidade}"
        n /= 1024
    return f"{n:.1f} TB"


def listar_pasta(subpasta: str = "") -> str:
    pasta = caminho_seguro(subpasta)
    if not pasta.is_dir():
        return f"'{pasta}' não é uma pasta."
    itens = []
    for entrada in os.scandir(pasta):
        gate.checar_parada()
        caminho = Path(entrada.path)
        if _proibido(caminho):
            continue
        try:
            info = entrada.stat()
        except OSError:
            continue
        tipo = "pasta" if entrada.is_dir() else _tamanho(info.st_size)
        itens.append((entrada.is_dir(), entrada.name.lower(), f"- {entrada.name} ({tipo}, "
                      f"mudou em {datetime.fromtimestamp(info.st_mtime):%d/%m/%Y})"))
    itens.sort()
    linhas = [i[2] for i in itens[:200]]
    extra = f"\n(e mais {len(itens) - 200} itens)" if len(itens) > 200 else ""
    return f"Conteúdo de {pasta} ({len(itens)} itens):\n" + "\n".join(linhas) + extra


def espaco(subpasta: str = "") -> str:
    """Só mostra o que ocupa espaço. Nunca apaga."""
    pasta = caminho_seguro(subpasta)
    disco = shutil.disk_usage(pasta)
    linhas = [f"Disco de {pasta.anchor or pasta}: {_tamanho(disco.free)} livres de {_tamanho(disco.total)} "
              f"({disco.used / disco.total:.0%} usado)."]
    inicio = time.monotonic()
    arquivos: list[tuple[int, Path]] = []
    por_pasta: dict[Path, int] = {}
    caches: dict[Path, int] = {}
    contados = 0
    cortado = False
    for raiz, dirs, nomes in os.walk(pasta):
        gate.checar_parada()
        raiz_p = Path(raiz)
        dirs[:] = [d for d in dirs if not _proibido(raiz_p / d) and not (raiz_p / d).is_symlink()]
        for nome in nomes:
            contados += 1
            if contados > LIMITE_ARQUIVOS or time.monotonic() - inicio > LIMITE_SEGUNDOS:
                cortado = True
                break
            caminho = raiz_p / nome
            if _proibido(caminho):
                continue
            try:
                tamanho = caminho.stat().st_size
            except OSError:
                continue
            arquivos.append((tamanho, caminho))
            relativo = caminho.relative_to(pasta)
            topo = pasta / relativo.parts[0] if len(relativo.parts) > 1 else caminho
            por_pasta[topo] = por_pasta.get(topo, 0) + tamanho
            for i, parte in enumerate(relativo.parts[:-1]):
                if parte.lower() in CACHES:
                    cache = pasta.joinpath(*relativo.parts[:i + 1])
                    caches[cache] = caches.get(cache, 0) + tamanho
                    break
        if cortado:
            break
    total = sum(t for t, _ in arquivos)
    linhas.append(f"Na pasta {pasta}: {_tamanho(total)} em {len(arquivos)} arquivos.")
    if cortado:
        linhas.append("(Parei de contar no meio: pasta grande demais. Os números são parciais.)")
    linhas.append("Itens que mais ocupam (dentro da pasta):")
    for caminho, tamanho in sorted(por_pasta.items(), key=lambda x: -x[1])[:10]:
        linhas.append(f"- {caminho.name} ({'pasta' if caminho.is_dir() else 'arquivo'}): {_tamanho(tamanho)}")
    linhas.append("Maiores arquivos:")
    for tamanho, caminho in sorted(arquivos, key=lambda x: -x[0])[:10]:
        linhas.append(f"- {caminho.relative_to(pasta)}: {_tamanho(tamanho)}")
    if caches:
        linhas.append("Caches (o programa recria sozinho se apagados):")
        for caminho, tamanho in sorted(caches.items(), key=lambda x: -x[1])[:10]:
            linhas.append(f"- {caminho.relative_to(pasta)}: {_tamanho(tamanho)}")
    linhas.append("Nada foi apagado.")
    return "\n".join(linhas)


def programas_abertos() -> str:
    """Os programas rodando que mais usam memória, juntando as várias janelas de um mesmo programa."""
    uso: dict[str, list[int]] = {}
    for p in psutil.process_iter(["name", "memory_info"]):
        gate.checar_parada()
        nome = p.info.get("name")
        memoria_p = p.info.get("memory_info")
        if not nome or memoria_p is None:
            continue
        uso.setdefault(nome, [0, 0])
        uso[nome][0] += memoria_p.rss
        uso[nome][1] += 1
    linhas = [f"{len(uso)} programas diferentes rodando. Os 15 que mais usam memória:"]
    for nome, (rss, qtd) in sorted(uso.items(), key=lambda x: -x[1][0])[:15]:
        linhas.append(f"- {nome}: {_tamanho(rss)}" + (f" ({qtd} processos)" if qtd > 1 else ""))
    return "\n".join(linhas)


def uso_do_computador() -> str:
    cpu = psutil.cpu_percent(interval=0.5)
    mem = psutil.virtual_memory()
    raiz = Path.home().anchor or "/"
    disco = shutil.disk_usage(raiz)
    ligado = datetime.now() - datetime.fromtimestamp(psutil.boot_time())
    horas = int(ligado.total_seconds() // 3600)
    linhas = [
        f"Sistema: {platform.system()} {platform.release()}",
        f"Processador: {cpu:.0f}% em uso ({psutil.cpu_count()} núcleos)",
        f"Memória: {_tamanho(mem.used)} de {_tamanho(mem.total)} em uso ({mem.percent:.0f}%)",
        f"Disco {raiz}: {_tamanho(disco.free)} livres de {_tamanho(disco.total)}",
        f"Ligado há: {horas // 24} dia(s) e {horas % 24} hora(s)",
    ]
    bateria = psutil.sensors_battery() if hasattr(psutil, "sensors_battery") else None
    if bateria:
        linhas.append(f"Bateria: {bateria.percent:.0f}%" + (" (na tomada)" if bateria.power_plugged else ""))
    return "\n".join(linhas)
