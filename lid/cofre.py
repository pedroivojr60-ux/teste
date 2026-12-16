"""Guarda e lê a chave da API no cofre do sistema.

No Windows o cofre é o Gerenciador de Credenciais; no Mac, o Chaveiro.
A chave nunca é gravada em arquivo do projeto nem impressa na tela.
"""
import keyring
from keyring.errors import KeyringError

SERVICO = "lid"
CONTA = "anthropic"


class ChaveAusente(Exception):
    pass


class CofreIndisponivel(Exception):
    pass


def _pegar() -> str | None:
    try:
        return keyring.get_password(SERVICO, CONTA)
    except KeyringError as e:
        raise CofreIndisponivel(f"Não consegui abrir o cofre do sistema: {e}") from e


def guardar(chave: str) -> None:
    try:
        keyring.set_password(SERVICO, CONTA, chave)
    except KeyringError as e:
        raise CofreIndisponivel(f"Não consegui abrir o cofre do sistema: {e}") from e


def ler() -> str:
    chave = _pegar()
    if not chave:
        raise ChaveAusente("Não achei a chave no cofre. Rode: uv run python -m lid chave")
    return chave


def existe() -> bool:
    return bool(_pegar())


def apagar() -> None:
    keyring.delete_password(SERVICO, CONTA)


# outros segredos (ex.: WhatsApp), cada um com o seu nome no mesmo cofre
def guardar_segredo(conta: str, valor: str) -> None:
    try:
        keyring.set_password(SERVICO, conta, valor)
    except KeyringError as e:
        raise CofreIndisponivel(f"Não consegui abrir o cofre do sistema: {e}") from e


def ler_segredo(conta: str) -> str | None:
    try:
        return keyring.get_password(SERVICO, conta)
    except KeyringError as e:
        raise CofreIndisponivel(f"Não consegui abrir o cofre do sistema: {e}") from e


def apagar_segredo(conta: str) -> bool:
    try:
        keyring.delete_password(SERVICO, conta)
        return True
    except KeyringError:
        return False
