# Claire on the Sea — guia para o Claude

Jogo 3D de exploração numa ilha tropical, feito pela Maria Clara (8 anos) com o papai.
Godot 4.7.2 (versão padrão, GDScript, não .NET), Forward Plus. O projeto mora no WSL
(Ubuntu) em `~/workspace/claire-on-the-sea`.

- **O que o jogo tem hoje:** `README.md` (descrição completa, controles, console).
- **O que vem pela frente:** `docs/roteiro.md` (a fonte da verdade do que construir).

## Regras de ouro

1. **Tudo é feito por código.** Ilha, mar, céu, modelos, animações e **todos os sons**
   são gerados em GDScript/shaders. Não adicione arquivos de áudio nem de cenário
   (`.wav`, `.ogg`, `.glb` de cenário...). As poucas exceções (modelos Kenney em
   `player/claire/`, a bandeira em `world/textures/`, as fontes) já existem; não crie
   novas sem o usuário pedir.
2. **Tudo em português do Brasil:** textos do jogo, comandos do console, comentários,
   nomes de lugares em `places`, mensagens de commit e documentação. Nomes de
   variáveis e funções ficam em inglês (como já está no código).
3. **Público: uma criança de 8 anos.** Nada assustador de verdade, nada de violência
   (o estilingue só *espanta* os albatrozes). O modo Fácil é o padrão e precisa de
   ajudas generosas; o Difícil fica no console. Textos curtos e simples na tela.
4. **README sempre atualizado.** Toda funcionalidade nova entra no `README.md` no mesmo
   commit, no estilo dele (frases simples, explicando para quem joga). Comando novo de
   console entra na tabela do console.
5. **Todo sistema novo ganha comandos de console** para testar sem jogar tudo
   (`/tp`, `/missao ...`, `/criar ...`). Isso é o que deixa o trabalho rápido.

## Como rodar e testar

O Godot está em `~/.local/share/godot/bin/Godot_v4.7.2-stable_linux.x86_64` (no WSL).

**Teste rápido (rodar sempre antes de dizer que terminou):** abre a ilha sem janela,
roda 300 frames e sai. Não pode aparecer `SCRIPT ERROR` nem `ERROR:` (o aviso de
"ObjectDB instances leaked" no fim é normal).

```sh
~/.local/share/godot/bin/Godot_v4.7.2-stable_linux.x86_64 --headless --path . \
  res://world/main.tscn --quit-after 300 2>&1 | grep -E "SCRIPT ERROR|ERROR:"
```

Se não sair nada, passou. O teste headless não mostra imagem nem som: mudanças visuais
ou de áudio precisam ser vistas pelo usuário no jogo. Diga isso ao terminar.

**Gerar o .exe:** veja "Gerando o .exe" no README. O hook local
`.claude/hooks/auto_export.sh` (fora do git) gera o .exe e copia para os Downloads do
Windows no fim de cada resposta.

## Arquitetura

- `ui/splash.tscn` é a primeira cena (logo do Pereira Games); ela carrega
  `world/main.tscn`, cujo script é `world/world.gd`.
- **`world/world.gd` monta tudo no `_ready()`**: terreno, mar, céu, construções,
  vegetação, bichos, sons, HUD, Claire, Cebola, console, menu de pausa, missão e
  abertura. Também guarda o relógio do dia (`time_of_day`, `daylight`, `dusk`), a maré
  (`water_level()`), a altura do chão (`ground_height()`), `places` (para o `/tp`),
  `counts` (para o `/status`), poleiros dos pássaros e formas do minimapa.
- **Não há autoloads.** Cada sistema recebe `world` (e às vezes `player`) por
  atributo e lê o que precisa dele: `mission.world = self`, `cebola.player = player`...
- Os scripts são carregados com `preload` em constantes (`const Hut := preload(...)`);
  quase nenhum usa `class_name`.
- Dois tipos de script:
  - **construtores** (`extends RefCounted`, funções estáticas que devolvem nós/meshes):
    `props.gd`, `hut.gd`, `mermaid_house.gd`, `bird_mesh.gd`, `bird_species.gd`,
    `audio_gen.gd`, `settings.gd`, `text_style.gd`;
  - **nós vivos** (`extends Node3D`, `CharacterBody3D`, `CanvasLayer`...) com
    `_process`: `birds.gd`, `sharks.gd`, `mission_albatross.gd`, `player.gd`, `cebola.gd`...
- **Sons:** `world/audio_gen.gd` sintetiza tudo (amostras PCM em `AudioStreamWAV`).
  Músicas longas são geradas em thread (`WorkerThreadPool`) para não travar a abertura.
- **Missões:** `world/mission_albatross.gd` (lógica, cena, ondas) + `ui/mission_hud.gd`
  (faixas de cinema, mira, quadro) + `world/albatross.gd`. É o modelo para missões novas.
- **Console:** `ui/console.gd`. Comandos são registrados em `_register()` com
  `_reg([nomes], callable, uso, descrição)` e implementados em `_cmd_*`.
- **Textos na tela:** use `ui/text_style.gd` para pegar a fonte certa (Clarigrafia ou
  Clarileitura, conforme a opção salva). O console é a única exceção.
- **Opções salvas:** `ui/settings.gd` (`user://`).

## Convenções de código

- Indentação com **tabs**, tipagem estática (`var x := 1.0`, `-> void`), como o resto.
- `##` para comentários de documentação acima de constantes, variáveis e funções;
  explicam *o quê e por quê* em português simples.
- Números mágicos viram constantes com comentário (veja o topo de `world.gd`).
- Aleatoriedade com `RandomNumberGenerator` semeado quando o resultado precisa ser
  igual em toda partida (a ilha usa `seed = 20261114`).
- Prefira arquivos novos a inchar os grandes (`lighthouse_interior.gd`, `birds.gd`,
  `mission_albatross.gd`, `world.gd` já passam de 1000 linhas).

## Commits

- Mensagem em português, uma linha, no formato `Assunto: o que mudou`
  (ex.: `Albatroz Mestre: o chefe da 3ª onda, maior, mais difícil e com som próprio`).
- Um commit por funcionalidade, já com o README atualizado.

## Trabalho em paralelo (vários agentes)

- Cada tarefa do `docs/roteiro.md` roda num branch/worktree próprio.
- `world/world.gd`, `ui/console.gd` e `README.md` são pontos de encontro: mexa neles o
  mínimo possível (uma chamada para montar o sistema novo, um `_reg` no console, um
  item no README) e deixe a lógica num arquivo novo. Assim os merges não brigam.
- Não mude a semente da ilha, o terreno ou a posição das construções existentes sem a
  tarefa pedir: outras tarefas dependem desses lugares.
- Marque a tarefa como feita no `docs/roteiro.md` no mesmo commit.
