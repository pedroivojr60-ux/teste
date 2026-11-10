# Lid · assistente pessoal do Pedro

Fase atual: **0 · Preparação**. A Lid ainda só sabe dizer "oi", e é esse o teste.

## Fase 0 no Windows, passo a passo

### 1. Conta e limite de gasto (no navegador)
1. Entre em <https://console.anthropic.com> com a sua conta.
2. Em **Billing**, confira o cartão e configure o limite mensal em **US$ 5**.
3. Em **API Keys**, clique em **Create Key** e dê o nome `lid`.
4. **Copie a chave e não cole em lugar nenhum além do passo 4 abaixo.**
   O botão de revogar a chave fica nessa mesma página (ícone de lixeira ao lado dela).

### 2. Instalar o `uv` (uma vez só)
O `uv` é um programa gratuito da empresa Astral (código aberto). Ele instala o Python
e as peças da Lid **dentro da pasta dela**, sem mexer no resto do computador.
Ele não roda em segundo plano e não tem acesso especial ao sistema.

Abra o **PowerShell** (menu Iniciar → digite *PowerShell*) e rode:

```powershell
winget show astral-sh.uv      # mostra o que vai ser instalado, confira o nome Astral
winget install astral-sh.uv
```

Feche e abra o PowerShell de novo depois de instalar.
Para desinstalar um dia: `winget uninstall astral-sh.uv`.

Não precisa instalar o Python separado: o `uv` baixa o Python certo sozinho no passo 3.

### 3. Baixar a Lid
1. Baixe o ZIP: <https://github.com/pedroivojr60-ux/teste/archive/refs/heads/claude/new-session-x5tfwh.zip>
2. Clique com o botão direito → **Extrair tudo** → escolha `C:\` e renomeie a pasta para `C:\Lid`.
3. No PowerShell:

```powershell
cd C:\Lid
uv sync
```

O `uv sync` baixa o Python e as bibliotecas `anthropic` (oficial, para falar com o Claude)
e `keyring` (para usar o cofre do Windows). Tudo fica em `C:\Lid\.venv`.

### 4. Guardar a chave no cofre do Windows

```powershell
uv run python -m lid chave
```

Cole a chave com o **botão direito do mouse** e aperte Enter. **Nada aparece na tela enquanto
você cola. É normal**: é para ninguém ver a chave por cima do seu ombro.
Ela vai para o **Gerenciador de Credenciais** do Windows, com o nome `lid`.

### 5. O teste do "oi" (o portão da Fase 0)

```powershell
uv run python -m lid testar
```

Deve aparecer algo assim:

```
Lid: Oi, Pedro! ...
(modelo claude-sonnet-5-5 · 40 tokens de entrada, 30 de saída · custo ≈ US$ 0.00038)
```

## Portão da Fase 0
- [ ] o `testar` respondeu com um "oi" e mostrou o custo
- [ ] o limite de US$ 5 está ativo no painel da Anthropic
- [ ] você sabe onde fica o botão de revogar a chave
- [ ] nenhum arquivo da pasta tem a chave (ela só está no cofre)

## Comandos
| Comando | O que faz |
|---|---|
| `uv run python -m lid chave` | guarda ou troca a chave no cofre |
| `uv run python -m lid testar` | chamada de teste ("diga oi") |
| `uv run python -m lid apagar-chave` | remove a chave do cofre |
| `uv run pytest` | roda os testes (não usam internet nem gastam nada) |

## Se der erro
| Mensagem | O que fazer |
|---|---|
| `uv não é reconhecido` | feche e abra o PowerShell; se continuar, reinstale o `uv` |
| `Não achei a chave no cofre` | rode o passo 4 |
| `erro 401` | a chave foi colada errada ou revogada: crie outra e refaça o passo 4 |
| `erro 402` | problema de cartão ou créditos no painel da Anthropic |
| `Não consegui falar com a Anthropic` | confira a internet |
