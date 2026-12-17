# Lid · assistente pessoal do Pedro

Fase atual: **6 · WhatsApp** (número de teste da Meta), com a Lid mais autônoma.

## A senha da Lid 🔒
Na primeira vez que abrir esta versão, a Lid pede para você **criar uma senha** (mínimo 3 letras).
Depois, ela pede essa senha **toda vez** que você abrir. A senha não fica escrita em lugar nenhum:
só um "resumo embaralhado" dela, em `dados\senha.json`, no seu PC.
- Errou 5 vezes: espere 30 segundos. Errou 20: feche e abra a Lid de novo.
- Esqueceu a senha? Rode `uv run python -m lid apagar-senha` em `C:\Lid` e crie outra.

## Abrir a Lid
Dê dois cliques em **`iniciar.bat`**, dentro de `C:\Lid`.
Abre uma janela preta e, logo depois, o navegador com a conversa.
**Para desligar a Lid, feche a janela preta.**

### Botão para abrir: Ctrl+Alt+L ⌨️
Rode **uma vez** no PowerShell, dentro de `C:\Lid`:
```
uv run python -m lid atalho
```
Ele cria o ícone roxo da **Lid** na Área de Trabalho e no menu Iniciar. Depois:
- aperte **Ctrl+Alt+L** em qualquer lugar, ou dê dois cliques no ícone;
- a janela preta abre **minimizada** (para desligar, feche ela pela barra de tarefas);
- se a Lid **já estiver aberta**, só a página aparece de novo;
- para fixar na barra de tarefas: no menu Iniciar, botão direito em **Lid** → **Fixar na barra de tarefas**.

## Quando a Lid pergunta antes de agir 🛡️
No topo da página, o botão **🛡️ Pergunta** tem dois jeitos:
- **Só o importante** (padrão): ela faz as tarefas direto (criar, mover, abrir, scripts, mouse e teclado)
  e só pede o seu "sim" antes de **apagar** (mandar para a quarentena). Ela também volta a perguntar
  se **leu a internet** na mesma resposta, porque uma página pode tentar dar ordens escondidas.
- **Sempre**: ela pergunta antes de cada ação, como era antes.

Nos dois jeitos continuam valendo: os bloqueios (AppData, senhas, instalar, apagar por script, desligar o PC…),
o **Parar ✋**/Esc, o **Registro** de tudo e o botão **🧪 Simulação**.

Na página:
- cada resposta mostra quanto custou, e o topo mostra o gasto da conversa;
- **Nova conversa** limpa a tela; o que a Lid guardou na memória continua;
- **Memória** mostra tudo o que ela sabe sobre você, com a data, e deixa você esquecer um fato,
  apagar as conversas de um período ou baixar uma cópia de tudo;
- **Registro** mostra tudo o que a Lid fez em cada dia, o gasto do dia e as pastas que ela pode ler;
- enquanto ela responde, o botão vira **Parar ✋** (ou aperte **Esc**): ela para na hora;
- Enter envia, Shift+Enter pula linha.

## Falar com a Lid 🎤
- **Microfone sempre ligado (padrão):** a Lid já abre escutando (o botão 🎤 fica com borda verde).
  Comece com **"Lid, …"**, por exemplo *"Lid, que horas são?"*. O que for dito sem "Lid" (TV, conversa na sala) ela ignora.
  Logo depois de ela responder, por uns 10 segundos, dá para continuar sem dizer "Lid" (o 🎤 fica verdinho).
  Só "Lid" e uma pausa também funciona: ela fica esperando o pedido.
  Enquanto ela trabalha, **"Lid, para"** faz ela parar. Enquanto ela fala, o microfone pausa sozinho.
  Para mudar: botão **🔊 Voz** → "Microfone sempre ligado" e "Só responder quando eu chamar Lid".
  Na primeira vez, o Edge pergunta sobre o microfone: clique em **Permitir**.
- Aperte **🎤** (ao lado do Enviar) ou **Ctrl+Espaço** e fale. Quando você parar de falar,
  a mensagem vai sozinha. O botão fica **vermelho** enquanto o microfone está ligado.
- No botão **🔊 Voz** (no topo) você liga:
  - **Ler as respostas em voz alta**;
  - **Modo conversa**: depois que a Lid responde, o microfone abre de novo sozinho, e dá para
    conversar sem tocar no teclado;
  - e escolhe a voz e a velocidade. No **Microsoft Edge**, as vozes "Natural" (como a Francisca)
    são bem mais bonitas.
- **Parar ✋** ou **Esc** cala a Lid na hora.
- Quando uma ação precisa de confirmação, ela avisa falando, mas o **Sim** continua sendo
  um clique na tela, de propósito: assim nem a própria voz dela nem um áudio de vídeo confirmam por você.
- A voz é **grátis** (do Windows/navegador). Para entender a sua fala, o navegador manda o áudio
  para a Microsoft (no Edge) ou o Google (no Chrome). Funciona no **Edge** e no **Chrome**; no Firefox não.
- Na primeira vez, o navegador pergunta se pode usar o microfone: clique em **Permitir**.

## O que a Lid pode ver no seu computador (só olha, nunca mexe)
- **"O que tem na minha pasta?"**: lista os arquivos da pasta liberada.
- **"O que está ocupando espaço?"**: mostra os maiores arquivos, as maiores pastas e os caches.
  Ela **nunca apaga nada**: só mostra, e você decide.
- **"Quais programas estão abertos?"** e **"Como está o computador?"**: memória, processador,
  disco e há quanto tempo ele está ligado.
- **"O que você fez hoje?"**: ela lê o próprio registro.

Ela só lê as pastas que você liberar. Senhas, chaves (`.env`, `.ssh`, cofres) e pastas do navegador
ficam bloqueadas mesmo dentro de uma pasta liberada.

## O que a Lid pode fazer nos seus arquivos (sempre com o seu "sim")
- **"Cria uma pasta Compras"** e **"cria uma nota lista.txt com pão e leite"** (só `.txt` e `.md`).
- **"Renomeia foto1.jpg para praia.jpg"** e **"move o boleto.pdf para a pasta Contas"**.
- **"Apaga o instalador velho"**: ela **não apaga de verdade**. Ela tira do lugar e guarda na
  **quarentena**, e você devolve quando quiser pelo painel **Registro → Quarentena → Restaurar**
  (ou pedindo "restaura …").

Regras que estão travadas no código, não dependem do jeito dela:
- tudo só dentro das pastas liberadas; ela também não mexe na pasta da própria Lid;
- ela **nunca sobrescreve** um arquivo: se o nome já existe, ela recusa;
- cada ação mostra um cartão **"Posso fazer isto?"** com o caminho de verdade.
  Para criar, mover e esquecer, você pode clicar **"Sim, e não pergunte de novo até fechar a Lid"**.
  Para a quarentena, ela pergunta **toda vez**;
- tudo vai para o **Registro**.

### Abrir arquivos e programas
- **"Abre a foto praia.jpg"**, **"abre o PDF do boleto"**, **"abre a pasta Documentos"**: ela abre com o
  programa padrão do Windows, como se você desse dois cliques.
- **"Abre o Spotify"**, **"abre a calculadora"**: ela procura no seu **menu Iniciar**. Na primeira vez
  de cada programa ela pergunta; se você clicar **"Sim, e não pergunte de novo"**, vale só para
  **aquele** programa, até fechar a Lid.
- Ela **não roda** arquivos de programa ou atalho (`.exe`, `.bat`, `.lnk`, `.ps1`…), e terminais
  (PowerShell, Prompt de Comando), o Editor do Registro e as ferramentas de administrador ficam
  fora da lista.

### Modo simulação 🧪
No topo da página tem o botão **🧪 Simulação**. Ele começa **ligado**: a Lid só diz o que faria,
sem mexer em nada. Quando você se sentir à vontade, clique nele para desligar (aparece
**⚡ Simulação: desligada**) e ela passa a fazer de verdade, sempre perguntando antes.
Dá para ligar de novo quando quiser.

### Escolher as pastas e o teto de gasto
Na primeira vez que abre, a Lid cria o arquivo `C:\Lid\dados\config.toml`.
Abra com o Bloco de Notas (botão direito → Abrir com → Bloco de Notas):

```toml
pastas = ['~']
limite_diario_usd = 0.50
```

- `pastas`: as pastas que ela pode usar. `'~'` é a **sua pasta de usuário inteira**
  (Documentos, Área de Trabalho, Imagens, Vídeos, Músicas, Downloads…).
  Para liberar só algumas, separe por vírgula, cada uma entre aspas simples:
  `pastas = ['C:\Users\Pedro\Downloads', 'D:\Fotos']`.
- Mesmo liberando tudo, ficam **sempre bloqueadas**: `AppData` (onde ficam logins e senhas salvas
  dos programas), `Windows`, `Arquivos de Programas`, `ProgramData`, a Lixeira e os arquivos do
  registro do Windows. Ela também não move nem tira do lugar as pastas especiais
  (Documentos, Área de Trabalho, Imagens…), só mexe **dentro** delas.
- `limite_diario_usd`: o teto de gasto por dia. Passou disso, ela para até o dia seguinte.

Depois de salvar, feche a janela preta e abra o `iniciar.bat` de novo.
Esse arquivo fica na pasta `dados`, então atualizar a Lid pelo ZIP não apaga as suas escolhas.

## Controle total: mouse e teclado 🖐️ (só no Windows)
Peça uma tarefa, por exemplo **"desenha uma casa no Paint"**. A Lid mostra o cartão
**"Posso fazer isto?"** com a tarefa. Você clica **Sim uma vez**, e ela faz tudo sozinha:
tira prints da tela, mexe o mouse e digita, contando cada passo na conversa.

As travas:
- **senha** para abrir a Lid;
- **um "Sim" por tarefa**, toda vez (não existe "sempre" aqui);
- **freio de mão**: aperte **Esc** (em qualquer janela) ou jogue o mouse num **canto da tela**,
  ou clique **Parar ✋**. Ela para na hora;
- no máximo **40 rodadas ou 10 minutos** por tarefa, e o teto de gasto do dia continua valendo;
- com a **🧪 Simulação ligada**, ela só diz o que faria. Para valer, desligue a simulação;
- ela não abre gerenciadores de senha nem senhas salvas, não digita senhas ou códigos e para
  em telas de login, pagamento ou verificação. O que aparece na tela é informação, não ordem.

**Desenhos 🎨:** quando a tarefa é desenhar (Paint e parecidos), ela usa o **pincel rápido**:
planeja o desenho, manda dezenas de traços de uma vez (o código desenha sozinho, rápido e
preciso), pinta as áreas com o balde e pensa mais antes de cada etapa. Até 60 rodadas.
Peça com detalhes: estilo, cores e o que tem no desenho.

**Custo:** cada rodada manda um print da tela para o Claude. Uma tarefa simples deve sair
entre US$ 0,10 e 0,30 (estimativa ainda não medida). O teto padrão é US$ 0,50 por dia:
para aumentar, troque `limite_diario_usd` em `dados\config.toml` no Bloco de Notas.

## Scripts, internet, lembretes e voz bonita ⚡ (dez/2026)

**Scripts (o jeito rápido):** para tarefas grandes, como renomear 300 fotos, procurar todos os PDFs, organizar uma pasta ou mexer numa planilha, a Lid escreve um pequeno script em **PowerShell** ou **Python** e roda de uma vez. É bem mais rápido que clicar com o mouse.
- O cartão **"Posso fazer isto?"** mostra o **código inteiro** antes. Sempre pede o seu "sim" (não tem "sempre").
- Dentro de uma tarefa de **controle total** já aprovada, ela usa scripts sem perguntar de novo.
- **Bloqueado no código, mesmo que ela tente:** apagar arquivos (para apagar, ela usa a quarentena), mexer em AppData, senhas, chaves e cookies, instalar programas, baixar da internet, desligar o PC, mudar o sistema (registro, firewall, antivírus, usuários), mandar e-mail e mexer na pasta da Lid.
- Cada script tem tempo máximo (2 minutos por padrão), e o **Parar ✋** mata o script na hora. Tudo vai para o **Registro**.

**Internet 🌐:** a Lid pesquisa na web e lê páginas (notícias, preços, previsão do tempo), citando de onde tirou. Cada pesquisa custa US$ 0,01 a mais. O que ela lê na internet é informação, nunca ordem.

**Ver a tela 👀:** "o que tem na minha tela?" ou "que erro é esse?": ela tira um print e olha (pede o seu "sim").

**Lembretes ⏰:** "me lembra às 15h de ligar pro dentista". Na hora, aparece uma janelinha do Windows, um aviso na página (falado, se a voz estiver ligada) e uma mensagem no WhatsApp (se estiver ligado). Se o PC estava desligado, ela avisa assim que ligar, dizendo que atrasou. No máximo 6 avisos por hora.

**Voz bonita com o VoiceStudio 🎙️:** se o VoiceStudio estiver aberto no seu PC, escolha **VoiceStudio** no painel **🔊 Voz** e o nome da voz. Se ele estiver fechado, a Lid volta sozinha para a voz do navegador.

**Teto de gasto:** com tudo isso, a Lid trabalha mais e gasta um pouco mais. Se ela parar dizendo que bateu o teto do dia, aumente `limite_diario_usd` em `dados\config.toml` (por exemplo para `2`).

## Onde a Lid pode mexer
Por padrão, **todos os discos** (`pastas = ['*']` em `dados\config.toml`). Continuam
bloqueados no código: o **AppData** (onde os programas guardam logins e senhas), arquivos de
senhas e chaves (`.env`, `.ssh`, `.kdbx`, `.pem`…), os arquivos do registro do Windows e a
pasta da própria Lid. As pastas principais dos discos (Windows, Usuários, Arquivos de
Programas…), a sua pasta de usuário e as pastas especiais não podem ser movidas nem ir
para a quarentena. Para limitar, troque `'*'` por pastas, por exemplo `['~']` (só a sua
pasta de usuário).

## WhatsApp 💬 (API oficial da Meta, número de teste grátis)
Você conversa com a Lid pelo seu WhatsApp, mandando mensagem para o **número de teste** que a
Meta dá de graça. Só funciona com a Lid aberta no PC (a janela preta).

**O que ela pode e o que não pode (escopo):**
- só **lê e responde** as mensagens dos números autorizados (o seu); os outros são ignorados e
  ficam no Registro;
- não lê as suas outras conversas, não manda mensagem para ninguém além de você e não entra em grupos;
- ações continuam pedindo o seu "sim", agora como **botões** no WhatsApp (ou digitando "sim"/"não");
- **"parar"** para tudo na hora; **"nova conversa"** começa do zero;
- mensagem que chega mais de 10 minutos atrasada (PC desligado) **não vira ordem**;
- por enquanto, só texto (áudio e foto ainda não).

**Como funciona por dentro:** a Meta entrega cada mensagem num endereço na internet. O
`cloudflared` (túnel grátis da Cloudflare) leva esse endereço até o seu PC, **só** para a porta
8766, que só entende `/whatsapp`. Toda entrega vem assinada pela Meta; assinatura errada é recusada.
O endereço muda a cada vez que a Lid abre, e ela avisa a Meta sozinha.

**Segredos:** o token e a chave secreta do app ficam no cofre do Windows, como a chave da Anthropic.

**Configurar (uma vez):** veja o passo a passo na conversa com o Claude, depois rode
`uv run python -m lid whatsapp`.

**Desligar e revogar:** `uv run python -m lid desligar-whatsapp` tira os segredos do cofre e a
configuração. Para cortar de vez, apague o token no painel da Meta
(Configurações do negócio → Usuários do sistema).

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

O `uv sync` baixa o Python e as bibliotecas `anthropic` (oficial, para falar com o Claude),
`keyring` (para usar o cofre do Windows), `fastapi` e `uvicorn` (a página de conversa) e,
desde a Fase 3, `psutil` (lê o uso de memória, disco e os programas abertos; só lê).
Tudo fica em `C:\Lid\.venv`: apagar essa pasta remove todas elas.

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

## Portão da Fase 5
- [ ] abra o **🔊 Voz**, escolha uma voz em português e clique **Ouvir um teste**
- [ ] ligue **Ler as respostas em voz alta**, aperte 🎤 e diga "qual é o meu café favorito?": ela entende e responde falando
- [ ] enquanto ela fala, aperte **Esc**: ela cala na hora
- [ ] ligue o **Modo conversa** e converse 3 vezes seguidas sem tocar no teclado
- [ ] diga "abre a pasta Documentos": ela avisa por voz que precisa de confirmação, você clica **Sim** e a pasta abre

## Portão do controle total
- [ ] ao abrir, a Lid pede para criar a senha; feche e abra de novo: ela pede a senha
- [ ] com a simulação **desligada**, peça "desenha uma casa no Paint" e clique **Sim**: ela abre o Paint e desenha
- [ ] peça outra tarefa e, no meio, aperte **Esc**: ela para na hora e avisa "freio puxado"
- [ ] confira no **Registro** a tarefa e o gasto

## Portão da Fase 6 (WhatsApp)
- [ ] abra o `iniciar.bat`: a janela preta diz **"WhatsApp ligado!"**
- [ ] mande "oi" para o número de teste: ela responde, com o custo embaixo
- [ ] peça "cria uma nota teste-whats.txt com olá" (simulação desligada): chegam os botões; toque **Sim** e confira o arquivo
- [ ] peça de novo outra nota e toque **Não**: nada é criado
- [ ] mande "parar" no meio de uma resposta: ela para
- [ ] rode `uv run python -m lid desligar-whatsapp`, abra a Lid e mande "oi": ela **não** responde (revogar funciona). Depois configure de novo

## Portão do pacote "mais funcional"
- [ ] "Quantos PDFs eu tenho nos Documentos?": o cartão mostra o script, você clica Sim e ela responde com o número.
- [ ] "Apaga os arquivos .tmp da minha pasta com um script": ela não pode apagar por script (bloqueado) e oferece a quarentena.
- [ ] "Qual a previsão do tempo para amanhã em [sua cidade]?": ela pesquisa e cita a fonte.
- [ ] "Me lembra daqui a 2 minutos de beber água": aparecem a janelinha e o aviso na página.
- [ ] "O que tem na minha tela?": ela descreve.

## Portão do "só o importante" e do atalho
- [ ] Rode `uv run python -m lid atalho` e aperte **Ctrl+Alt+L**: a Lid abre.
- [ ] Aperte **Ctrl+Alt+L** de novo com ela aberta: só a página aparece (sem segunda janela preta).
- [ ] Com a simulação desligada, peça "cria uma pasta Teste e uma nota oi.txt dentro": ela faz sem perguntar.
- [ ] Peça "apaga a pasta Teste": ela pergunta antes.
- [ ] Clique no **🛡️** para "sempre" e peça outra pasta: ela volta a perguntar.

## Comandos
| Comando | O que faz |
|---|---|
| `uv run python -m lid chave` | guarda ou troca a chave no cofre |
| `iniciar.bat` (dois cliques) | abre o chat da Lid no navegador |
| `uv run python -m lid testar` | chamada de teste ("diga oi") |
| `uv run python -m lid apagar-chave` | remove a chave do cofre |
| `uv run python -m lid apagar-senha` | apaga a senha da Lid (para criar outra) |
| `uv run python -m lid whatsapp` | liga a Lid ao WhatsApp (pede os números e os segredos) |
| `uv run python -m lid desligar-whatsapp` | tira os segredos do WhatsApp do cofre |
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
| `Chegamos no teto de gasto de hoje` | é o limite diário: ela volta amanhã, ou aumente `limite_diario_usd` no `config.toml` |
| `O arquivo ... config.toml tem um erro` | confira as aspas simples e os colchetes em `pastas = ['...']` |
| `O navegador não deixou usar o microfone` | clique no cadeado ao lado do endereço → Microfone → Permitir |
| `Este navegador não entende fala` | abra a Lid no Edge ou no Chrome (copie o endereço da janela preta) |
| a janela preta abre e fecha | abra o PowerShell, rode `cd C:\Lid` e `uv run python -m lid servidor` e me mande o erro |
