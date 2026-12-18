# Coliseu ⚔️

Jogo de combate medieval corpo a corpo em primeira pessoa, numa arena tipo coliseu.
Visual dark fantasy low-poly com texturas pixeladas geradas por shader: leve e sem arquivos de imagem.

![Menu](prints/01_menu.png)

## Como abrir e jogar

1. Baixe o **Godot 4.6 ou mais novo** (versão padrão, não a .NET): https://godotengine.org/download
2. Abra o Godot, clique em **Importar** e escolha o arquivo `coliseu/project.godot`.
3. Aperte **F5** (ou o botão ▶ no canto superior direito) para jogar.

### Gerar o executável (.exe)

No Godot: **Projeto → Exportar → Adicionar… → Windows Desktop**. Na primeira vez ele pede
para baixar os "modelos de exportação" (é só clicar em baixar). Depois, **Exportar projeto** gera o `.exe`.

## Controles

| Tecla | Ação |
|---|---|
| WASD | mover |
| Shift | correr (gasta vigor) |
| Espaço | pular |
| Botão esquerdo | corte horizontal (alterna direita/esquerda) |
| Roda p/ cima ou E | golpe por cima |
| Roda p/ baixo ou R | estocada |
| Botão direito | defender. Apertar logo antes do golpe chegar = **APARAR** |
| Q | finta (cancela o golpe durante a preparação) |
| F | chute (quebra a defesa) |
| 1 a 6 | trocar de arma |
| Esc | pausa |

## Estrutura

```
coliseu/
├── project.godot          configuração do projeto
├── scenes/main.tscn       cena principal (quase tudo é montado por código)
├── shaders/               céu noturno e superfícies pixeladas (tijolo, pedra, couro, metal)
├── scripts/
│   ├── game.gd            autoload: controles, sons sintetizados, materiais, efeitos
│   ├── main.gd            fluxo do jogo: menu, ondas, pontos, pausa, derrota
│   ├── arena.gd           constrói o coliseu, o público e a iluminação
│   ├── fighter.gd         base do combate: fases do golpe, acertos, bloqueio, vigor
│   ├── player.gd          jogador em 1ª pessoa
│   ├── bot.gd             inteligência dos gladiadores inimigos
│   ├── character_model.gd boneco low-poly animado por código
│   ├── weapons.gd         tabela de armas e modelos
│   └── hud.gd             interface e menus
├── tools/screenshots.*    ferramenta que tira prints automáticos do jogo
└── prints/                prints da versão atual
```

Mais detalhes do design em [GDD.md](GDD.md).

## Créditos dos modelos

- **Personagens:** *Modular RPG Characters*, de System G6 (Qoma), licença CC0, via opengameart.org.
  Foram convertidos para `.glb` com o script `tools/blender`. Veja `assets/g6/LEIA-ME.txt`.
- **Animações:** baseadas nos pacotes *KayKit Character Pack: Adventurers* e *Skeletons*, de Kay Lousberg
  (kaylousberg.com), licença CC0. Foram transferidas para o esqueleto humano com `tools/retarget.gd`.
- **Coliseu, armas e manoplas:** modelados por código no Blender (`tools/blender/coliseu.py` e `tools/blender/weapons.py`).
- **Sons:** impactos, cortes e passos dos pacotes *Impact Sounds* e *RPG Audio*, de Kenney (kenney.nl),
  licença CC0 (`assets/sons/`). Vento dos golpes, torcida e trombeta são sintetizados em `scripts/game.gd`.
