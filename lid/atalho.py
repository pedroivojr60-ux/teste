"""Atalho para abrir a Lid: ícone na Área de Trabalho e no menu Iniciar, com a tecla Ctrl+Alt+L.

    uv run python -m lid atalho

O atalho abre o iniciar.bat com a janela preta minimizada. Se a Lid já estiver aberta,
o iniciar.bat só mostra a página dela de novo (não abre uma segunda Lid).
"""
import os
import subprocess
import sys
from pathlib import Path

from lid import memoria

RAIZ = Path(__file__).resolve().parent.parent
TECLA = "CTRL+ALT+L"

# o PowerShell recebe os caminhos por variáveis de ambiente: nada de montar comando com texto solto
SCRIPT = r"""
$ErrorActionPreference = 'Stop'
$shell = New-Object -ComObject WScript.Shell
$lugares = @(
  @{ Pasta = [Environment]::GetFolderPath('Desktop');  Tecla = $env:LID_TECLA },
  @{ Pasta = [Environment]::GetFolderPath('Programs'); Tecla = '' }
)
foreach ($l in $lugares) {
  $a = $shell.CreateShortcut((Join-Path $l.Pasta 'Lid.lnk'))
  $a.TargetPath = $env:LID_ALVO
  $a.WorkingDirectory = $env:LID_PASTA
  $a.IconLocation = $env:LID_ICONE + ',0'
  $a.WindowStyle = 7
  $a.Description = 'Abrir a Lid'
  if ($l.Tecla) { $a.Hotkey = $l.Tecla }
  $a.Save()
  Write-Output (Join-Path $l.Pasta 'Lid.lnk')
}
"""


def fazer_icone(destino: Path) -> Path:
    """Desenha o ícone da Lid (círculo roxo com um L) num arquivo .ico."""
    from PIL import Image, ImageDraw, ImageFont

    lado = 256
    img = Image.new("RGBA", (lado, lado), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for y in range(lado):                              # degradê roxo → rosa, como o avatar da página
        t = y / lado
        cor = (int(124 + (236 - 124) * t), int(58 + (72 - 58) * t), int(237 + (153 - 237) * t), 255)
        d.line([(0, y), (lado, y)], fill=cor)
    mascara = Image.new("L", (lado, lado), 0)
    ImageDraw.Draw(mascara).ellipse([8, 8, lado - 8, lado - 8], fill=255)
    redondo = Image.new("RGBA", (lado, lado), (0, 0, 0, 0))
    redondo.paste(img, mask=mascara)
    d = ImageDraw.Draw(redondo)
    try:
        fonte = ImageFont.truetype("segoeuib.ttf" if sys.platform == "win32" else "DejaVuSans-Bold.ttf", 160)
    except OSError:
        fonte = ImageFont.load_default(size=160)
    d.text((lado / 2, lado / 2 + 6), "L", font=fonte, fill="white", anchor="mm")
    destino.parent.mkdir(parents=True, exist_ok=True)
    redondo.save(destino, sizes=[(16, 16), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    return destino


def criar() -> int:
    if sys.platform != "win32":
        print("O atalho só funciona no Windows.")
        return 1
    icone = fazer_icone(memoria.PASTA_DADOS / "lid.ico")
    ambiente = {**os.environ, "LID_ALVO": str(RAIZ / "iniciar.bat"), "LID_PASTA": str(RAIZ),
                "LID_ICONE": str(icone), "LID_TECLA": TECLA}
    r = subprocess.run(["powershell", "-NoProfile", "-NonInteractive", "-Command", SCRIPT],
                       env=ambiente, capture_output=True, text=True, timeout=60)
    if r.returncode != 0:
        print("Não consegui criar o atalho. O Windows disse:")
        print((r.stderr or r.stdout).strip()[-1500:])
        return 1
    print("Pronto! Criei o atalho da Lid:")
    for linha in r.stdout.split("\n"):
        if linha.strip():
            print("  •", linha.strip())
    print()
    print("Para abrir a Lid: aperte Ctrl+Alt+L, ou dois cliques no ícone da Área de Trabalho,")
    print("ou procure \"Lid\" no menu Iniciar. Se ela já estiver aberta, só a página aparece de novo.")
    print("Para fixar na barra de tarefas: no menu Iniciar, botão direito em Lid → Fixar na barra de tarefas.")
    return 0
