# Progresso da Lid

## Fase 0 · Preparação (portão passou em dez/2026)
**Pronto:** comando para guardar a chave no cofre do sistema, teste do "oi" com custo, mensagens de erro em português, guia no LEIA-ME.

**Testado e funcionou (no computador da nuvem, Linux):** os 5 testes automáticos (custo, junção do texto, recusa, cofre falso, chave ausente) e a mensagem clara quando o cofre não está disponível.

**Testado pelo Pedro no Windows:** instalação com `uv`, chave guardada no cofre do Windows e o teste do "oi" respondendo.

**Escolhas:** modelo `claude-sonnet-5-5` (US$ 2 / US$ 10 por milhão de tokens), esforço baixo para respostas curtas. Se o modelo recusar um pedido, a API tenta de novo em um modelo reserva (`fallbacks: "default"`).

**Custo medido:** o Pedro não informou o valor exato do teste do "oi".

**Pendente de confirmação:** limite de US$ 5 ativo no painel da Anthropic.

## Fase 1 · Chat no navegador (portão passou em dez/2026)
**Pronto:** `iniciar.bat`, servidor local (só `127.0.0.1`, com senha nova a cada vez que liga), página de conversa com resposta em pedaços, custo por resposta e total da conversa, botão de nova conversa, avisos claros quando a internet cai ou a Lid está desligada, persona da Lid (Apêndice A).

**Testado e funcionou (no computador da nuvem):** 15 testes automáticos, incluindo o fluxo real do SDK com a API simulada, senha obrigatória, 10 trocas somando o custo, recusa fora do histórico e internet caída. A página foi aberta num navegador de teste: a resposta apareceu com o custo, e com o servidor desligado apareceu o aviso.

**Testado pelo Pedro no Windows:** o `iniciar.bat` e a conversa real pela página ("deu certo, funcionou").

**Ainda não medido:** o cache de prompt reduzindo o custo de verdade (a persona é curta: o cache só deve começar a valer quando a conversa crescer).

**Escolhas:** o histórico guarda a resposta inteira da API (inclusive os blocos de pensamento, como a API exige); uma resposta recusada sai do histórico junto com a pergunta. Data e hora ficaram de fora da persona por enquanto, para não quebrar o cache.

## Fase 2 · Memória (portão passou em dez/2026)
**Pronto:** memória em `dados/memoria.db` (SQLite, fora do git) com fatos e registro das conversas com busca sem acento; ferramentas `lembrar`, `esquecer` e `buscar_memoria`; detecção de contradição (a Lid pergunta qual vale antes de trocar um fato); bloqueio de senha, chave, CPF e cartão no código; data de hoje, fatos e os 5 trechos mais parecidos de conversas anteriores vão junto de cada mensagem, marcados como dado; painel **Memória** na página para ver, esquecer, apagar um período e exportar; cada ferramenta usada aparece na resposta (🧠, 🧹, 🔎).

**Testado e funcionou (no computador da nuvem):** 29 testes automáticos, incluindo uma rodada completa com ferramenta pelo SDK (API simulada), contradição, busca "reuniao" → "reunião", segredos recusados e o fato continuando lá depois de reabrir o arquivo. O painel foi usado num navegador de teste: guardar, listar, esquecer e apagar período funcionaram.

**Testado pelo Pedro no Windows:** o portão da memória com o Claude de verdade ("deu certo, próximo passo").

**Escolhas:** as lembranças vão dentro da mensagem do Pedro (e não no prompt de sistema), para não quebrar o cache nem o pensamento guardado. A Lid não tem ferramenta para apagar conversas: só o Pedro, pelo painel, com confirmação. A camada de resumos diários do manual ficou para depois: com poucas conversas, a busca basta.

**Pendente:** reduzir o tamanho do bloco de memória quando houver muitos fatos (hoje vão até 100 por mensagem).

## Fase 3 · Mãos que só leem (portão passou em dez/2026)
**Pronto:** portão de risco no código (`lid/gate.py`, Apêndice B): toda ferramenta tem cor (V só lê, A muda algo que dá para desfazer, R sem volta) e quem confirma é o Pedro, com um clique na página; registro de tudo em `dados/auditoria.jsonl`, só acrescentando; teto de gasto diário (`dados/gasto.json`, padrão US$ 0,50); botão **Parar ✋** e tecla Esc que interrompem a resposta e as ferramentas no meio; ferramentas de leitura: listar pasta, o que ocupa espaço (só mostra), programas abertos, uso do computador e ver o registro; pastas permitidas em `dados/config.toml` (padrão: Downloads), com o caminho real conferido (sem `..` nem atalhos para fora) e bloqueio de `.env`, `.ssh`, chaves e dados do navegador; painel **Registro** na página; `esquecer` virou amarelo e pede confirmação.

**Testado e funcionou (no computador da nuvem):** 55 testes automáticos (26 novos): caminhos proibidos recusados (`..`, absoluto fora, `.env`, `.ssh`, atalho para fora), espaço sem apagar nada, cores do portão (verde direto, amarelo com "sempre", vermelho toda vez), teto diário, registro só acrescentando, Parar no meio da varredura, do texto (pelo SDK com API simulada) e do servidor, e o cartão de confirmação esperando o clique. Num navegador de teste: o botão Parar e o Esc pararam a resposta, o cartão apareceu e o "Sim" funcionou, e o Registro mostrou tudo.

**Testado pelo Pedro no Windows:** o portão da Fase 3 com o Claude de verdade ("deu certo"), depois de aprovar a instalação do `psutil`.

**Escolhas:** nenhuma ferramenta desta fase muda arquivos. O "sim, sempre" vale só até fechar a Lid. Sem clique em 5 minutos, a confirmação conta como "não". Ao apertar Parar, a resposta pela metade não entra no histórico, e o custo dela é aproximado (a API só conta a saída no fim).

**Pendente para a Fase 4:** ações amarelas e vermelhas de verdade (mover para a quarentena, criar arquivos), modo simulação e perfil separado do navegador.

## Fase 4 · Mãos que agem (portão principal passou em dez/2026)
**Pronto:** ferramentas que mexem em arquivos (`lid/acoes.py`), todas só dentro das pastas liberadas: criar pasta (A), criar nota `.txt`/`.md` (A), mover/renomear (A), mandar para a quarentena (R) e restaurar (A), mais ver a quarentena (V). Nunca sobrescreve; "apagar" é mover para `dados/quarentena` com a origem anotada; o resultado de cada ação é conferido depois (o arquivo existe mesmo? saiu mesmo do lugar?). Os caminhos são conferidos **antes** de perguntar ao Pedro, então ele só confirma o que dá para fazer, vendo o caminho real (e o tamanho, na quarentena). Modo simulação, começando ligado, com botão no topo da página. A pasta da própria Lid ficou bloqueada. Painel Registro com a lista da quarentena e o botão Restaurar.

**Testado e funcionou (no computador da nuvem):** 67 testes automáticos (12 novos): simulação sem mexer em nada, criar e conferir conteúdo, nunca sobrescrever, só `.txt`/`.md`, renomear e mover para dentro, "não" não mexe, caminhos fora (origem, destino e `..`) recusados sem perguntar, pasta liberada inteira e pasta da Lid protegidas, quarentena pedindo toda vez (o "sempre" não vale), restaurar sem sobrescrever e sem aceitar caminho no código, Parar antes de agir. No navegador de teste: simulação, desligar com aviso, cartão vermelho só com Sim/Não, quarentena e Restaurar.

**Testado pelo Pedro no Windows:** o portão da Fase 4 com a pasta de usuário liberada ("deu certo").

**Escolhas:** ficaram de fora, por enquanto, abrir programas, baixar arquivos, mexer no navegador e enviar mensagens (o perfil separado do navegador entra quando houver ação no navegador). A quarentena não se esvazia sozinha: só o Pedro apaga de verdade, pelo Explorador de Arquivos, na pasta `dados\quarentena`.

**Ajuste pedido pelo Pedro (dez/2026):** em vez de só o Downloads, a Lid passa a usar a pasta de usuário inteira (`pastas = ['~']`, o novo padrão). Quem ainda tinha o arquivo padrão antigo, sem editar, é atualizado sozinho; um arquivo editado à mão não é tocado. Em troca, ficaram bloqueadas no código `AppData`, `Windows`, `Arquivos de Programas`, `ProgramData`, a Lixeira, `System Volume Information` e os arquivos do registro (`NTUSER.DAT`), pelo nome e pelas variáveis do Windows, e as pastas especiais (Documentos, Área de Trabalho…) não podem ser movidas nem ir para a quarentena. 4 testes novos (71 no total).

**Abrir arquivos e programas (dez/2026, testado pelo Pedro: "deu certo"):** `abrir_arquivo` (A) abre arquivo ou pasta liberada com o programa padrão e recusa executáveis e atalhos (`.exe`, `.bat`, `.lnk`, `.ps1`, `.vbs`…); `listar_programas` (V) e `abrir_programa` (A) usam a lista do menu Iniciar que o próprio Windows dá (`Get-StartApps`, que inclui os apps da Microsoft Store) e abrem pelo `shell:AppsFolder`; terminais, Editor do Registro, ferramentas de administrador, desinstaladores, Python e WSL ficam fora da lista. O "sim, sempre" de programa vale só para aquele programa. 10 testes novos (81 no total). **Não testado:** o `Get-StartApps` e a abertura de verdade, que só existem no Windows.

## Fase 5 · Voz (portão passou em dez/2026)
**Decisão (dez/2026):** as vozes da OpenAI que o Pedro tinha escolhido (`tts-1`, `gpt-4o-mini-tts`) têm desligamento anunciado para 6/1/2027, e a transcrição para fevereiro de 2027; o substituto indicado é um modelo de tempo real que não serve de troca direta. O Pedro escolheu começar com a **voz grátis** do navegador/Windows e trocar por uma paga depois.

**Pronto:** botão 🎤 e atalho Ctrl+Espaço (reconhecimento de fala do navegador, em pt-BR, com o texto aparecendo enquanto ele fala e envio sozinho no fim); leitura das respostas em voz alta (vozes do Windows/Edge, com as "Natural" primeiro), em frases, sem emojis, links e caminhos longos; modo conversa (o microfone abre de novo depois da resposta); escolha de voz e velocidade, guardadas só neste navegador; Parar/Esc também cala a voz e fecha o microfone; aviso falado quando há cartão de confirmação (o "Sim" continua sendo clique); a persona sabe que a fala pode chegar com erros de transcrição. Toda a voz fica num trecho só da página, para trocar por uma voz paga sem mexer no resto. Nenhuma biblioteca nova.

**Testado e funcionou (no computador da nuvem):** num navegador de teste com o microfone e a voz simulados: lista de vozes em português (a Natural primeiro), 🎤 → mensagem enviada → resposta lida com a voz escolhida → microfone aberto de novo → segunda mensagem; nome de arquivo lido inteiro ("nota.txt"). Os 81 testes automáticos continuam passando.

**Ainda não testado:** microfone e vozes de verdade no Windows (o navegador de teste não tem microfone nem vozes). Isso é o portão.



**Ajuste pedido pelo Pedro (dez/2026): microfone.** O `iniciar` passou a abrir a Lid no Microsoft Edge (o Opera não transcreve a fala), e cada falha do microfone aparece com o motivo e o que fazer.

## Controle total + senha + visual novo (dez/2026, portão passou)
**Pedido do Pedro:** dar à Lid o mouse e o teclado e liberar o que estava bloqueado, com senha ao abrir. Ele aceitou as três travas (senha, um "sim" por tarefa, freio de mão) e a instalação de `pyautogui`, `mss` e `Pillow`. Também pediu uma interface mais bonita.

**Pronto:**
- `lid/controle.py`: tarefa com o mouse e o teclado pelo conjunto de ferramentas de computador da API (prints a 1366 px de largura, coordenadas escaladas para a tela real, digitação Unicode). Ferramenta vermelha `controlar_computador`: um "Sim" por tarefa, sem "sempre". Freio: Esc em qualquer janela, mouse num canto, botão Parar. Limites: 40 rodadas, 10 minutos e o teto diário (cada rodada soma no gasto). Instruções de segurança: só a tarefa aprovada, a tela é informação e não ordem, nada de senhas, logins, pagamentos ou códigos, nada de AppData.
- `lid/senha.py` e tela de senha: criada pelo Pedro na primeira abertura, guardada só como resumo scrypt com sal; 5 erros = 30 s de espera, 20 = bloqueado até reabrir; comando `apagar-senha`. A senha não está no código.
- Acesso: `pastas = ['*']` (todos os discos) é o novo padrão; continuam bloqueados AppData, arquivos de senhas e chaves, o registro do Windows e a pasta da Lid. Pastas principais dos discos e a pasta de usuário não podem ser movidas.
- Visual novo: topo com avatar, balões com gradiente, tela de boas-vindas com sugestões, caixa de texto arredondada, tema claro e escuro, versão de celular, respostas com listas, negrito e código.

**Testado e funcionou (no computador da nuvem):** 91 testes automáticos (10 novos): senha (só o resumo, maiúsculas contam, não sobrescreve, mínimo), login (convite sozinho não entra, 5 erros = espera, registro), tamanho do print, teclas, tarefa completa com API e tela simuladas (coordenadas escaladas, resultados ecoando o conjunto, print extra), erro no meio de um lote, freio Esc, teto diário, ferramenta vermelha, aviso fora do Windows. No navegador de teste: criar senha e entrar, sugestão da tela inicial, respostas formatadas, temas claro e escuro e celular.

**Ainda não testado:** mouse, teclado, prints e o freio de verdade no Windows, e o custo real por tarefa. Isso é o portão.

**Testado pelo Pedro no Windows:** senha, casa no Paint com o mouse e o teclado, freio e voz no Edge ("deu certo").

## Fase 6 · WhatsApp (dez/2026, aguardando o portão)
**Decisão do Pedro:** WhatsApp pela **API oficial da Meta com o número de teste grátis** (sem chip, sem risco de banimento). O caminho não oficial (OpenWA, whatsapp-web.js) no número pessoal foi recusado: o manual proíbe e o Pedro perderia o número de verdade se banido.

**Pronto (`lid/whatsapp.py`):** endereço próprio na porta 8766 (só `/whatsapp`), túnel `cloudflared` aberto pela Lid, inscrição automática do endereço na Meta (pelo app, com plano B pela conta do WhatsApp), verificação da assinatura da Meta, só números autorizados (aceita o celular com e sem o 9), mensagens repetidas respondidas uma vez, mensagens atrasadas (>10 min) não viram ordem, "parar" e "nova conversa", confirmações como botões (vermelho sem "sempre"), texto no formato do WhatsApp e cortado em pedaços. Usa o mesmo motor e o mesmo portão da página; página e WhatsApp dividem a mesma trava (uma coisa de cada vez). Segredos no cofre; comandos `whatsapp` e `desligar-whatsapp`.

**Testado e funcionou (no computador da nuvem):** 119 testes automáticos (28 novos): números, assinatura, leitura do pacote da Meta, endereço recusando assinatura errada e sem outras rotas, conversa de ponta a ponta, número estranho ignorado, repetida, atrasada, áudio, botões Sim/Não/"sim" digitado, parar cancelando a pergunta, botão velho, vermelho sem "sempre", configuração sem estragar o resto, formato dos pedidos à Meta, plano B da inscrição, erros explicados, túnel lendo o endereço (com um cloudflared falso).

**Ainda não testado:** a Meta de verdade (inscrição do endereço, entrega, botões), o túnel de verdade e o cloudflared no Windows. Isso é o portão.

**Pincel rápido (dez/2026, pedido do Pedro: "a casa ficou horrível"):** o modo controle total ganhou a ferramenta própria `tracar` (ao lado do conjunto de computador da API): o Claude manda dezenas de traços de uma vez, nas coordenadas do print, e o código desenha cada um com o botão apertado, com pontos intermediários a cada 6 px e o freio (Esc/Parar) conferido a cada traço. Tarefas de desenho ganham instruções de ilustração (contornos fechados, balde, conferir no print), esforço alto e até 60 rodadas. 4 testes novos (123 no total). **Não testado:** desenhar de verdade no Paint e o custo real (estimativa: US$ 0,50 a 1,00 por desenho caprichado, acima do teto diário padrão).

## Pacote "mais funcional" (dez/2026, aguardando o portão)
**Pedido do Pedro:** "quero que ela mexa no PC rápido igual o Codex e todo o resto, pode fazer tudo de uma vez… deixe ela o mais funcional possível".

**Pronto:**
- `lid/terminal.py` e a ferramenta vermelha `rodar_comando`: scripts PowerShell ou Python mostrados no cartão de confirmação; lista de bloqueio como segunda camada (apagar, segredos, instalar, rede, ofuscação, mudanças no sistema, e-mail, pasta da Lid); pasta precisa estar liberada; tempo máximo; Parar mata o processo; saída marcada como dado. Também disponível dentro do controle total (sem nova confirmação, com a mesma lista de bloqueio e registro).
- Pesquisa e leitura de páginas pela API (`web_search`/`web_fetch`), com o custo das pesquisas somado e `pause_turn` continuado.
- `ver_tela` (amarelo).
- `lid/lembretes.py`: criar, listar, cancelar; vigia pelo relógio a cada 15 s; atrasados avisam que atrasaram; no máximo 6 por hora; saídas: janelinha do Windows, página (falada) e WhatsApp.
- VoiceStudio como motor de voz opcional (`/api/voz`), com volta automática para a voz do navegador.
- WhatsApp: confirmação com código comprido manda o código antes dos botões.
- Até 25 rodadas de ferramentas por resposta; instruções para fazer a tarefa inteira sem perguntar o que dá para descobrir.

**Testado e funcionou (no computador da nuvem):** 168 testes automáticos (45 novos): scripts Python de verdade (saída, erro, tempo esgotado, Parar), lista de bloqueio (15 perigosos bloqueados, 6 normais passando), vermelho sempre perguntando, simulação, script dentro do controle total, lembretes (relógio, uma vez só, atraso, limite por hora, canal quebrado), avisos na página, pesquisa com pausa e custo, VoiceStudio aberto e fechado, WhatsApp com código comprido.

**Ainda não testado:** PowerShell de verdade no Windows, a janelinha do Windows, o print do `ver_tela`, o VoiceStudio de verdade e a pesquisa com o Claude de verdade. Isso é o portão.

## Só o importante + atalho Ctrl+Alt+L (dez/2026, aguardando o portão)
**Pedido do Pedro:** "remover a questão de perguntar se pode fazer a ação para tarefas, só deixar se for algo muito importante" e "um botão para apertar e abrir a Lid".

**Decisão:** o manual pede confirmação sempre para ações vermelhas; o Pedro, dono do PC, pediu o contrário para tarefas. Ficou assim:
- Novo modo `perguntar` (botão 🛡️, guardado em `dados/estado.json`): **"importante"** (padrão) ou **"sempre"** (o jeito antigo).
- No "importante", só pergunta o que tem `importante=True` (hoje: mandar para a quarentena; no futuro: enviar para outras pessoas, gastar dinheiro). O "sempre" nunca vale para o importante.
- Proteção contra ordens escondidas: se a Lid usou pesquisa ou leitura de páginas na resposta (`gate.LEU_A_INTERNET`), qualquer ação que não seja só leitura volta a pedir o "sim" até o fim daquela resposta.
- Continuam: bloqueios de pasta e da lista de scripts, simulação, Parar/Esc, registro, teto de gasto, instruções de segurança do controle total.
- `lid atalho`: ícone (desenhado com o Pillow em `dados/lid.ico`) na Área de Trabalho (com Ctrl+Alt+L) e no menu Iniciar, janela minimizada. Se a Lid já estiver aberta, o `iniciar.bat` só reabre a página (endereço guardado em `dados/endereco.txt`) e a janela fecha sozinha; só fica pausada se der erro.

**Testado e funcionou (no computador da nuvem):** 181 testes automáticos (13 novos): padrão "importante", tarefas sem pergunta, apagar perguntando sempre, bloqueios valendo, internet voltando a perguntar e zerando a cada resposta, modo "sempre", API do botão, reabrir a página, porta ocupada por outro programa, ícone, atalho chamando o PowerShell. No navegador de teste: o botão 🛡️ alternando e salvando.

**Ainda não testado:** o atalho e a tecla Ctrl+Alt+L de verdade no Windows. Isso é o portão.

## Microfone sempre ligado (dez/2026, aguardando o portão)
**Pedido do Pedro:** "faça com que o microfone fique sempre aberto ao abrir ela".

**Pronto (lid/web/index.html):** escuta contínua separada do botão 🎤, ligada ao entrar na página (padrão ligado). Palavra de chamada "Lid" (padrão ligado, aceita variações como "lide", "lead"), janela de 10 s sem chamada depois de cada resposta e 8 s depois de só "Lid". Pausa enquanto a Lid fala e enquanto o botão 🎤 é usado; religa quando o navegador encerra a escuta, e desiste com aviso se cair rápido 6 vezes ou faltar permissão. Durante o trabalho, só aceita "Lid, para". Aviso de privacidade atualizado (o áudio vai para o serviço de fala do navegador enquanto a página está aberta).

**Testado e funcionou (navegador de teste, microfone e voz simulados):** abre escutando, ignora frase sem "Lid", manda "Lid, cria uma nota" sem a palavra "Lid", fala com o microfone pausado, volta a escutar e aceita o seguimento sem "Lid", ignora depois de 10 s, "Lid" sozinho fica atenta. 181 testes automáticos continuam passando.

**Ainda não testado:** microfone de verdade no Edge (permissão sem clique, escuta contínua por muito tempo, se "Lid" é bem reconhecido). Isso é o portão.
