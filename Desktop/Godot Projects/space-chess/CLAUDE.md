# CLAUDE.md — space-chess (Azuware)

## Visão geral
Jogo de xadrez temático espacial para Android, desenvolvido em Godot 4 + GDScript.
Dois modos principais: Clássico (vs algoritmo offline) e Galáxia (dopamine loop infinito).
Projeto Azuware — paleta navy/cyan, glow shaders, estética espacial dentro das
capacidades nativas do Godot (tudo em 2D com ilusão de profundidade via shader).

---

## Stack
- Engine: Godot 4
- Linguagem: GDScript exclusivamente
- Plataforma alvo: Android (via Godot Android Export Template)
- 100% offline — sem API keys, sem serviços externos, sem modelos de linguagem
- Stretch goal separado e não prioritário: modo Ollama (ver seção específica)

---

## Modos de jogo

### Clássico
- Xadrez padrão FIDE completo: roque, en passant, promoção, afogamento, repetição de lances
- Oponente: algoritmo Minimax + Alpha-Beta Pruning em GDScript puro
  - Minimax NÃO é IA no sentido moderno — é um algoritmo determinístico e matemático
  - Não aprende, não usa modelo, não precisa de internet — é lógica pura de árvore de decisão
  - A dificuldade é controlada pela profundidade de busca (quantos lances à frente ele calcula)
- 4 níveis de dificuldade:
  - Recruta    → depth 2 (comete erros básicos)
  - Soldado    → depth 3 (joga razoável)
  - Comandante → depth 5 (joga bem)
  - Almirante  → depth 7 + heurísticas PST (joga como avançado)
- Save automático de partida em andamento

### Galáxia (Infinito)
- Ondas progressivas de oponentes com dificuldade crescente
- Score acumulado infinito com multiplicadores de combo por captura consecutiva
- Peças inimigas têm poderes especiais por onda (ver seção de poderes)
- Jogador também tem poderes desbloqueáveis por score (ver seção de poderes)
- Sem timer por padrão — tensão vem do combo decay e das habilidades inimigas
- Leaderboard local (sem online)
- Derrota = reinicia a onda atual (não zera o score total — encoraja continuidade)

### Stretch Goal — Modo Ollama (baixa prioridade)
- Usuário precisa ter Ollama rodando localmente na mesma máquina/rede
- Jogo faz HTTP GET para `http://localhost:11434`
- Board é enviado em notação FEN, resposta parseada como lance UCI
- É um modo "curiosidade" — inconsistente por natureza, não competitivo
- Tratar falha de conexão com mensagem amigável e fallback para Minimax

---

## Poderes das peças (Modo Galáxia)

### Peças inimigas
| Poder | Descrição |
|---|---|
| Escudo | Peça ignora 1 captura (precisa ser capturada duas vezes) |
| Fantasma | Peça pode atravessar outras peças uma vez por turno |
| Regeneração | Peça capturada volta ao tabuleiro em posição aleatória após 2 turnos |
| Sobrecarga | Ao capturar uma peça do jogador, reduz combo atual em 50% |

### Poderes do jogador (desbloqueados por score)
| Poder | Custo (score) | Descrição |
|---|---|---|
| Buraco Negro | 500 pts | Remove uma peça inimiga aleatória do tabuleiro |
| Escudo Quântico | 300 pts | Protege uma peça sua da próxima captura |
| Salto Temporal | 400 pts | Desfaz o último lance inimigo |
| Pulso EMP | 600 pts | Desativa os poderes de todas as peças inimigas por 1 turno |

> Novos poderes podem ser adicionados sem quebrar a arquitetura — usar sistema de componentes/tags nas peças.

---

## Arquitetura de scripts

### Regra fundamental
Toda lógica de xadrez vive em scripts GDScript **sem herdar Node** — são classes puras,
testáveis isoladamente, sem dependência de cena. Nodes de cena só chamam essas classes.

```
space-chess/
├── CLAUDE.md
├── project.godot
├── scenes/
│   ├── main_menu.tscn
│   ├── board/
│   │   ├── board.tscn          # Tabuleiro visual + input de toque
│   │   ├── square.tscn         # Casa individual com highlight shader
│   │   └── piece.tscn          # Peça visual com animações
│   ├── ui/
│   │   ├── hud_classic.tscn    # HUD do modo clássico
│   │   ├── hud_galaxy.tscn     # HUD do modo galáxia (score, combo, poderes)
│   │   └── game_over.tscn
│   └── fx/
│       ├── capture_explosion.tscn   # GPUParticles2D de captura
│       └── combo_text.tscn          # Texto flutuante de combo
├── scripts/
│   ├── engine/                 # LÓGICA PURA — sem Node
│   │   ├── constants.gd        # Valores de peças, cores, tamanho do board
│   │   ├── board_state.gd      # Array 8x8, histórico, FEN, detecção de xeque
│   │   ├── move_generator.gd   # Movimentos legais por tipo de peça
│   │   └── ai_minimax.gd       # Minimax + Alpha-Beta + tabelas PST
│   └── game/                   # LÓGICA DE JOGO — herda Node
│       ├── game_controller.gd  # Orquestra turnos, modos, vitória/derrota
│       ├── score_manager.gd    # Score, combo, multiplicadores
│       ├── power_manager.gd    # Poderes do jogador e das peças inimigas
│       └── save_manager.gd     # Persistência de partida e leaderboard
├── assets/
│   ├── sprites/
│   │   ├── pieces/             # Sprites temáticos por peça (brancas e pretas/inimigas)
│   │   └── board/              # Tabuleiro base e casas
│   ├── shaders/
│   │   ├── glow.gdshader       # Glow em peças e casas destacadas
│   │   ├── nebula_bg.gdshader  # Fundo de nebulosa animada com noise
│   │   └── pulse.gdshader      # Pulsação em peças sob xeque
│   └── audio/
│       ├── sfx/                # Sons de movimento, captura, xeque, power-up
│       └── music/              # Trilha ambiente (loop)
└── export/
    └── android/
```

---

## Convenções de código

- Coordenadas internas: `[row][col]` onde `(0,0)` = a1 (inferior esquerdo, lado branco)
- Peças como inteiros: positivo = branco, negativo = preto/inimigo, 0 = vazio
- Constantes em `constants.gd`:
  ```gdscript
  const EMPTY  = 0
  const PAWN   = 1
  const KNIGHT = 2
  const BISHOP = 3
  const ROOK   = 4
  const QUEEN  = 5
  const KING   = 6
  # Peça inimiga = valor negativo (ex: Torre inimiga = -4)
  ```
- Nunca misturar lógica de engine com lógica de Node/cena
- Poderes implementados como tags/dicionário na peça, não como subclasses

---

## Visual (capacidades nativas do Godot — sem assets 3D holográficos)

| Elemento | Abordagem |
|---|---|
| Paleta base | Navy `#0A0F2C` + Cyan `#00E5FF` + Ouro `#FFD700` (xeque/alerta) |
| Peças | Sprites 2D temáticos com idle animation (AnimationPlayer) |
| Tema das peças | Torre=Nave de guerra, Rei=Planeta, Rainha=Estrela, Cavalo=Fighter, Bispo=Satélite, Peão=Asteroide |
| Casas destacadas | Shader de glow pulsante em movimentos válidos |
| Xeque | Shader de pulsação vermelha no Rei em perigo |
| Captura | GPUParticles2D com explosão de partículas cyan/ouro |
| Fundo | Shader de nebulosa com noise animado + paralaxe suave |
| Combo | Texto flutuante com escala animada (Tween) |
| Power-up ativado | Flash de tela + onda de shockwave (shader simples) |

> Manter tudo em 2D. Ilusão de profundidade via escala, paralaxe e camadas de shader.
> NÃO tentar simular hologramas 3D reais — o resultado visual 2D bem feito é superior.

---

## Roadmap de sprints

### Sprint 1 — Engine core (sem gráficos)
**Objetivo:** Xadrez funcionando no terminal/output, sem nenhuma cena.
- [ ] `constants.gd` com valores de peças e tamanho do board
- [ ] `board_state.gd` — array 8x8, setup inicial, histórico de lances
- [ ] `move_generator.gd` — movimentos legais: Peão, Torre, Bispo, Cavalo, Rainha, Rei
- [ ] Movimentos especiais: roque (kingside e queenside), en passant, promoção
- [ ] Detecção de xeque, xeque-mate e afogamento
- [ ] Import/export FEN (facilita debug e save)
- [ ] Teste via `print()` no `_ready()` de uma cena vazia

### Sprint 2 — Algoritmo oponente + Modo Clássico jogável
**Objetivo:** Partida completa jogável, UI básica funcional.
- [ ] `ai_minimax.gd` — Minimax com Alpha-Beta Pruning
- [ ] Tabelas PST (Piece-Square Tables) para heurística de posição
- [ ] 4 níveis de dificuldade por profundidade de busca
- [ ] Cena de tabuleiro com input de toque (selecionar peça → ver movimentos → confirmar)
- [ ] Highlight de casas válidas
- [ ] Detecção de fim de jogo com tela de resultado
- [ ] `save_manager.gd` — salvar/carregar partida em andamento

### Sprint 3 — Tema espacial
**Objetivo:** Visual completo do modo Clássico.
- [ ] Sprites das peças (brancas e pretas) com tema espacial
- [ ] Idle animation leve nas peças (AnimationPlayer)
- [ ] Shader de nebulosa no fundo com paralaxe
- [ ] Shader de glow nas casas destacadas
- [ ] Shader de pulsação no Rei em xeque
- [ ] GPUParticles2D para captura de peças
- [ ] SFX: movimento, captura, xeque, xeque-mate
- [ ] Trilha ambiente em loop

### Sprint 4 — Modo Galáxia (Infinito)
**Objetivo:** Segundo modo completo com sistema de poderes e score.
- [ ] `score_manager.gd` — score, combo, multiplicadores, decay de combo
- [ ] Sistema de ondas com escala de dificuldade
- [ ] `power_manager.gd` — poderes do jogador (Buraco Negro, Escudo, Salto Temporal, EMP)
- [ ] Poderes das peças inimigas (Escudo, Fantasma, Regeneração, Sobrecarga)
- [ ] HUD do modo Galáxia (score em tempo real, barra de combo, botões de poder)
- [ ] Leaderboard local (top 10 scores)
- [ ] Efeitos visuais de power-up (flash de tela, shockwave shader)
- [ ] Texto flutuante de combo com Tween
- [ ] Feedback sonoro específico do modo (captura em sequência, power-up ativado)

### Sprint 5 — Polish + Android Export
**Objetivo:** Build funcional no dispositivo.
- [ ] Menu principal com seleção de modo e dificuldade
- [ ] Ajuste de UI para diferentes resoluções e aspect ratios Android
- [ ] Teste de performance no dispositivo (alvos: 60fps, APK < 50MB)
- [ ] Ícone, splash screen, nome do app
- [ ] Configuração do Export Template Android no Godot
- [ ] Assinatura do APK para Google Play (conta Azuware já configurada)
- [ ] Playtest completo nos dois modos

### Stretch Goal — Modo Ollama (sprint extra, baixa prioridade)
- [ ] Detecção de disponibilidade via HTTP para `localhost:11434`
- [ ] Envio do estado do board em FEN e parse da resposta UCI
- [ ] Fallback gracioso para Minimax se Ollama não responder
- [ ] Tela de configuração do endpoint (para rodar em rede local)

---

## O que NÃO fazer
- Não usar assets 3D com efeito holográfico real — fora do escopo nativo do Godot 2D
- Não integrar Stockfish — overkill para mobile, Minimax resolve
- Não colocar funcionalidades online/multiplayer nesta versão
- Não misturar lógica de engine (`scripts/engine/`) com lógica de Node
- Não começar o tema visual antes do Sprint 1 estar testado e funcionando
