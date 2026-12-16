# Coliseu: documento de design (GDD)

## Visão
Combate medieval corpo a corpo, rápido e "legível", numa arena cheia de público.
Visual low-poly com cores chapadas, leve para rodar em qualquer PC.

## Pilares
1. **Combate de habilidade.** Ganha quem lê o golpe do inimigo, apara na hora certa e finta bem.
2. **Arena viva.** O público reage aos abates; o coliseu é o palco e o personagem principal.
3. **Variedade de armas.** Cada arma muda o ritmo da luta.

## Combate (implementado)
Todo golpe tem três fases: **preparação** (dá para ler e fintar), **golpe** (causa dano)
e **recuperação** (vulnerável).

- **Corte horizontal**: varre um arco de 160°, pode acertar mais de um inimigo.
- **Golpe por cima**: mais lento, mais dano, cone estreito.
- **Estocada**: mais rápida, alcance +0,3 m, cone bem estreito.
- **Chute**: pouco dano, quebra a defesa e deixa o alvo cambaleando.
- **Defender**: bloqueia golpes de frente gastando vigor. Sem vigor, a guarda quebra.
- **Aparar**: defender nos primeiros 0,28 s antes do golpe chegar. O atacante cambaleia
  e você ganha um **contra-ataque** com preparação 40% mais rápida.
- **Finta**: cancela a preparação (custa vigor) para enganar quem vai aparar.
- **Interrupção**: levar dano durante a preparação cancela o seu golpe.
- **Combos**: dá para emendar o próximo golpe no meio da recuperação.

## Armas (implementado)
| Arma | Estilo |
|---|---|
| Espada Longa | equilibrada |
| Montante | alcance longo |
| Machado de Guerra | lento e brutal |
| Machadinha | rápida e curta |
| Maça | drena o vigor de quem defende |
| Martelo de Guerra | golpe por cima devastador |

## Modo de jogo atual: Sobrevivência em ondas
Gladiadores entram pelos portões em ondas cada vez maiores e mais habilidosos.
No máximo 2 ou 3 atacam ao mesmo tempo; os outros cercam. Vencer uma onda recupera vida.

## Próximos passos (ideias)
- [ ] Sons gravados de verdade e música
- [ ] Animações mais ricas (golpes com o corpo todo, reação a impacto)
- [ ] Escudos e armas de arremesso
- [ ] Desmembramento / decapitação estilizada
- [ ] Mais modos: duelo 1x1, torneio com chaveamento, chefe "Campeão do Imperador"
- [ ] Multijogador online (Godot tem rede embutida: começar com duelo 1x1)
- [ ] Personalização do gladiador (elmo, túnica, cores)
- [ ] Menu de opções (sensibilidade do mouse, FOV, volume)
- [ ] Build automática do `.exe` pelo GitHub Actions
