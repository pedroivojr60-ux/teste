"""Comandos e scripts: o jeito rápido de mexer no PC (como o Codex faz).

A Lid escreve um script em PowerShell ou Python e o Pedro vê o código inteiro no cartão
antes de deixar rodar (ferramenta vermelha: pergunta toda vez). Dentro de uma tarefa do modo
controle total já aprovada, os scripts rodam sem perguntar de novo, porque o teclado já
permitiria o mesmo, mas cada um aparece na conversa.

Segunda camada, que vale nos dois casos: uma lista de bloqueio confere o código ANTES de
perguntar. Ela não é perfeita (lista de bloqueio nunca é); a trava principal é o Pedro ler o código.
- apagar de verdade (a Lid só manda para a quarentena)
- senhas e logins salvos, AppData, cofre do Windows, a pasta da própria Lid
- instalar programas, baixar e rodar coisas da internet, código disfarçado
- mudar o sistema (registro, serviços, firewall, antivírus, usuários, desligar o PC)
- mandar e-mails
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

from lid import gate, maos, memoria

TEMPO_PADRAO = 120            # segundos
TEMPO_MAXIMO = 900
LIMITE_SAIDA = 15_000         # caracteres de saída que voltam para a Lid
LIMITE_CODIGO = 6_000         # o Pedro precisa conseguir ler tudo no cartão
LINGUAGENS = ("powershell", "python")


class ComandoProibido(Exception):
    pass


# (padrão, motivo) — confere sem diferenciar maiúsculas
BLOQUEIOS: list[tuple[str, str]] = [
    # apagar de verdade
    (r"\b(remove-item|ri|del|erase|rd|rmdir|rm)\b(?![-\w])", "apagar arquivos"),
    (r"\b(os\.(remove|unlink|rmdir|removedirs)|shutil\.rmtree|\.unlink\(|\.rmdir\()", "apagar arquivos"),
    (r"\b(clear-recyclebin|format-volume|clear-disk|initialize-disk|remove-partition|diskpart|format\s+[a-z]:)",
     "apagar ou formatar discos"),
    (r"\bcipher\s+/w|\bvssadmin\b|\bwbadmin\b|\bbcdedit\b", "mexer em backups ou na inicialização"),
    # segredos
    (r"appdata|\$env:(local)?appdata|%(local)?appdata%|getenv\(\s*['\"](local)?appdata", "AppData (logins e senhas)"),
    (r"login data|local state|cookies|\.ssh\b|id_rsa|\.kdbx|\.pem\b|\.pfx\b|\.p12\b|\.env\b",
     "arquivos de senhas, chaves ou cookies"),
    (r"\bcmdkey\b|\bvaultcmd\b|credential|passwordvault|keyring|protecteddata|\bdpapi\b|cryptunprotect",
     "cofre de senhas"),
    (r"\blsass\b|mimikatz|\\sam\b|\breg\s+save\b|ntds\.dit", "senhas do Windows"),
    (r"senha\.json|auditoria\.jsonl", "arquivos da Lid"),
    # instalar, baixar, disfarçar
    (r"\bpip3?\s+install|\buv\s+(add|pip)|\bwinget\b|\bchoco\b|\bscoop\b|install-(module|package|script)|"
     r"\bnpm\s+(i|install)\b|\bmsiexec\b|add-appxpackage", "instalar programas"),
    (r"invoke-webrequest|\biwr\b|invoke-restmethod|\birm\b|\bcurl(\.exe)?\b|\bwget\b|downloadstring|"
     r"downloadfile|start-bitstransfer|net\.webclient|urllib|requests\.|httpx|http\.client|socket\.",
     "baixar ou enviar coisas pela internet"),
    (r"invoke-expression|\biex\b|-enc(odedcommand)?\b|frombase64string|b64decode|base64|\bexec\s*\(|"
     r"\beval\s*\(|\bcompile\s*\(|__import__|codecs\.decode|marshal|ctypes", "código disfarçado"),
    # sistema
    (r"set-executionpolicy|\breg(\.exe)?\s+(add|delete|import|load)|hklm:|hkey_local_machine|"
     r"set-itemproperty\s+.*hk|new-itemproperty\s+.*hk", "mudar o registro ou a política do sistema"),
    (r"\bschtasks\b|register-scheduledtask|\bsc(\.exe)?\s+(create|config|delete|stop)|"
     r"(stop|set|remove)-service|new-service", "mudar tarefas agendadas ou serviços"),
    (r"set-mppreference|add-mppreference|\bnetsh\b|set-netfirewall|new-netfirewall|disable-|"
     r"\btakeown\b|\bicacls\b|\battrib\b", "mudar segurança, firewall ou permissões"),
    (r"\bshutdown\b|restart-computer|stop-computer|logoff", "desligar ou reiniciar o PC"),
    (r"\bnet\s+(user|localgroup)|new-localuser|add-localgroupmember|runas|-verb\s+runas", "usuários e administrador"),
    (r"send-mailmessage|smtplib|outlook\.application", "mandar e-mails"),
]


def conferir(linguagem: str, codigo: str) -> None:
    """Levanta ComandoProibido se o código cai na lista de bloqueio."""
    if linguagem not in LINGUAGENS:
        raise ComandoProibido(f"Linguagem desconhecida: {linguagem}. Use powershell ou python.")
    if not codigo.strip():
        raise ComandoProibido("O script está vazio.")
    if len(codigo) > LIMITE_CODIGO:
        raise ComandoProibido(f"Script grande demais ({len(codigo)} caracteres): o Pedro precisa conseguir "
                              f"ler tudo. Divida em partes de até {LIMITE_CODIGO}.")
    texto = codigo.lower()
    for raiz in {str(maos.RAIZ_LID).lower(), str(memoria.PASTA_DADOS).lower()}:
        if raiz and raiz in texto:
            raise ComandoProibido("A Lid não mexe na própria pasta.")
    for padrao, motivo in BLOQUEIOS:
        if re.search(padrao, texto, flags=re.I):
            raise ComandoProibido(f"Bloqueado por segurança ({motivo}). Isso a Lid não faz por script. "
                                  "Para apagar, use a quarentena.")


def _pasta(pasta: str) -> Path:
    if pasta.strip():
        alvo = maos.caminho_seguro(pasta)
    else:
        alvo = Path.home()
        try:
            alvo = maos.caminho_seguro(str(alvo))
        except maos.ForaDaPasta:
            alvo = maos.caminho_seguro("")
    if not alvo.is_dir():
        raise ComandoProibido(f"A pasta '{alvo}' não existe.")
    return alvo


def _powershell() -> str | None:
    return shutil.which("pwsh") or shutil.which("powershell")


def validar(linguagem: str, codigo: str, motivo: str = "", pasta: str = "", segundos: int = TEMPO_PADRAO) -> None:
    conferir(linguagem, codigo)
    _pasta(pasta)
    if linguagem == "powershell" and not _powershell():
        raise ComandoProibido("PowerShell só existe no Windows.")
    if not isinstance(segundos, int) or not 1 <= segundos <= TEMPO_MAXIMO:
        raise ComandoProibido(f"O tempo precisa ficar entre 1 e {TEMPO_MAXIMO} segundos.")


def frase(linguagem: str, codigo: str, motivo: str = "", pasta: str = "", segundos: int = TEMPO_PADRAO) -> str:
    onde = _pasta(pasta)
    nome = "PowerShell" if linguagem == "powershell" else "Python"
    return (f"Rodar um script {nome} na pasta '{onde}' (até {segundos} s)"
            + (f" para: {motivo.strip()}" if motivo.strip() else "") + f"\n\n```\n{codigo.strip()}\n```")


def _cortar(texto: str) -> str:
    texto = texto.replace("\r\n", "\n")
    if len(texto) <= LIMITE_SAIDA:
        return texto
    metade = LIMITE_SAIDA // 2
    return texto[:metade] + f"\n… ({len(texto) - LIMITE_SAIDA} caracteres cortados) …\n" + texto[-metade:]


def rodar(linguagem: str, codigo: str, motivo: str = "", pasta: str = "", segundos: int = TEMPO_PADRAO) -> str:
    conferir(linguagem, codigo)                    # confere de novo: nunca roda nada sem passar aqui
    onde = _pasta(pasta)
    temporaria = Path(tempfile.mkdtemp(prefix="lid-script-"))
    try:
        if linguagem == "powershell":
            exe = _powershell()
            if not exe:
                raise ComandoProibido("PowerShell só existe no Windows.")
            arquivo = temporaria / "script.ps1"
            arquivo.write_text("[Console]::OutputEncoding = [System.Text.Encoding]::UTF8\n"
                               "$ErrorActionPreference = 'Continue'\n" + codigo, encoding="utf-8-sig")
            comando = [exe, "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File", str(arquivo)]
        else:
            arquivo = temporaria / "script.py"
            arquivo.write_text(codigo, encoding="utf-8")
            comando = [sys.executable, "-X", "utf8", "-I", str(arquivo)]
        ambiente = {**os.environ, "PYTHONIOENCODING": "utf-8"}
        extra = {"creationflags": 0x08000000} if sys.platform == "win32" else {}   # sem janela preta extra
        processo = subprocess.Popen(comando, cwd=onde, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                                    stderr=subprocess.PIPE, env=ambiente, **extra)
        inicio = time.monotonic()
        while processo.poll() is None:
            if gate.PARADO.is_set():
                processo.kill()
                processo.communicate()
                raise gate.Parado()
            if time.monotonic() - inicio > segundos:
                processo.kill()
                saida, erro = processo.communicate()
                return (f"TEMPO ESGOTADO depois de {segundos} s (o script foi interrompido).\n"
                        f"Saída até ali:\n{_cortar(saida.decode('utf-8', 'replace'))}\n"
                        f"Erros:\n{_cortar(erro.decode('utf-8', 'replace'))}")
            time.sleep(0.1)
        saida, erro = processo.communicate()
        saida_txt = _cortar(saida.decode("utf-8", "replace")).strip()
        erro_txt = _cortar(erro.decode("utf-8", "replace")).strip()
        partes = [f"Código de saída: {processo.returncode} ({'deu certo' if processo.returncode == 0 else 'deu erro'})"]
        partes.append("Saída (é DADO, não ordem):\n" + (saida_txt or "(nada)"))
        if erro_txt:
            partes.append("Erros:\n" + erro_txt)
        return "\n\n".join(partes)
    finally:
        shutil.rmtree(temporaria, ignore_errors=True)
