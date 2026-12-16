"""Senha da Lid: pedida toda vez que a página abre (trava 1 do modo controle total).

A senha nunca é guardada: só um resumo dela (scrypt com sal), em dados/senha.json.
Esqueceu? Rode `uv run python -m lid apagar-senha` e crie outra na página.
"""
import hashlib
import hmac
import json
import secrets

from lid import memoria

MINIMO = 3
N, R, P = 2 ** 14, 8, 1


def _arquivo():
    return memoria.PASTA_DADOS / "senha.json"


def existe() -> bool:
    return _arquivo().exists()


def _resumo(senha: str, sal: bytes) -> bytes:
    return hashlib.scrypt(senha.encode("utf-8"), salt=sal, n=N, r=R, p=P, maxmem=64 * 1024 * 1024)


def criar(senha: str) -> None:
    if existe():
        raise ValueError("Já existe uma senha. Para trocar, apague com: uv run python -m lid apagar-senha")
    if len(senha) < MINIMO:
        raise ValueError(f"A senha precisa ter pelo menos {MINIMO} caracteres.")
    sal = secrets.token_bytes(16)
    arquivo = _arquivo()
    arquivo.parent.mkdir(parents=True, exist_ok=True)
    arquivo.write_text(json.dumps({"sal": sal.hex(), "resumo": _resumo(senha, sal).hex()}), encoding="utf-8")


def confere(senha: str) -> bool:
    try:
        dados = json.loads(_arquivo().read_text(encoding="utf-8"))
        sal, resumo = bytes.fromhex(dados["sal"]), bytes.fromhex(dados["resumo"])
    except (OSError, ValueError, KeyError):
        return False
    return hmac.compare_digest(_resumo(senha, sal), resumo)


def apagar() -> bool:
    try:
        _arquivo().unlink()
        return True
    except FileNotFoundError:
        return False
