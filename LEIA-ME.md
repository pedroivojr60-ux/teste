# Lid · assistente pessoal do Pedro

Fase atual: **2 · Memória**.

## Abrir a Lid
Dê dois cliques em **`iniciar.bat`**, dentro de `C:\Lid`.
Abre uma janela preta e, logo depois, o navegador com a conversa.
**Para desligar a Lid, feche a janela preta.**

Na página:
- cada resposta mostra quanto custou, e o topo mostra o gasto da conversa;
- **Nova conversa** limpa a tela; o que a Lid guardou na memória continua;
- **Memória** mostra tudo o que ela sabe sobre você, com a data, e deixa você esquecer um fato,
  apagar as conversas de um período ou baixar uma cópia de tudo;
- Enter envia, Shift+Enter pula linha.

## Como a memória funciona
- **"Lembra que meu café favorito é espresso"**: ela guarda um fato. Aparece 🧠 na resposta.
- **"O que você sabe sobre mim?"**: ela conta os fatos, com a data de cada um.
- **"Esquece o café"**: ela apaga o fato. Aparece 🧹 na resposta.
- Se você disser algo que contradiz um fato guardado, ela pergunta qual vale antes de trocar.
- Ela também consegue procurar no que vocês conversaram antes, mesmo sem acento
  ("reuniao" acha "reunião"), e diz a data ("em 14/12 você me disse…").
- Ela não guarda senha, chave, CPF ou cartão, mesmo que você peça.

Tudo fica em `C:\Lid\dados\memoria.db`, só no seu computador. Essa pasta nunca vai para o GitHub.
O que vai para a Anthropic, a cada mensagem, é o texto da conversa e as lembranças que ajudam
a responder aquela mensagem.

A página só funciona no seu computador: ela não fica visível na internet nem na sua rede,
e só abre com a senha que o `iniciar.bat` cria cada vez que liga.

## Atualizar para uma versão nova
1. Feche a janela preta da Lid, se estiver aberta.
2. Baixe o ZIP de novo: <https://github.com/pedroivojr60-ux/teste/archive/refs/heads/claude/new-session-x5tfwh.zip>
3. Abra a pasta de dentro do ZIP, selecione tudo (Ctrl+A), copie (Ctrl+C), entre em `C:\Lid`, cole (Ctrl+V)
   e escolha **Substituir os arquivos no destino**.
4. A chave continua no cofre: não precisa guardar de novo. Na primeira vez, o `iniciar.bat`
   demora um pouquinho mais porque baixa as peças novas.

## Instalação (feita uma vez, na Fase 0)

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

## Portão da Fase 2
- [ ] diga "lembra que meu café favorito é …", **feche a janela preta**, abra o `iniciar.bat` de novo
      e pergunte "qual é o meu café favorito?": ela sabe, e diz de quando é
- [ ] fale de uma reunião (com acento) e, numa conversa nova, pergunte sobre a "reuniao" (sem acento):
      ela acha e cita a data
- [ ] diga outro café favorito: ela pergunta qual vale antes de trocar
- [ ] "o que você sabe sobre mim?" bate com o painel **Memória**
- [ ] pelo painel, esqueça um fato: ele some da lista e ela não lembra mais

## Comandos
| Comando | O que faz |
|---|---|
| `uv run python -m lid chave` | guarda ou troca a chave no cofre |
| `iniciar.bat` (dois cliques) | abre o chat da Lid no navegador |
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
| `A porta 8765 já está em uso` | a Lid já está aberta em outra janela preta: feche-a e abra de novo |
| `Não consegui falar com a Lid` (na página) | a janela preta foi fechada: abra o `iniciar.bat` |
| a janela preta abre e fecha | abra o PowerShell, rode `cd C:\Lid` e `uv run python -m lid servidor` e me mande o erro |
