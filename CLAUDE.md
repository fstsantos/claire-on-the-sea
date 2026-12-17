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

**Pasta nova (worktree de agente):** o `.godot/` (o cache de importação) fica fora do
git, então numa pasta recém-criada o teste rápido falha (`Cannot open file
'res://.godot/imported/...'`). Importe o projeto uma vez antes:

```sh
~/.local/share/godot/bin/Godot_v4.7.2-stable_linux.x86_64 --headless --path . --import
```

A importação leva segundos e mostra uns `ERROR:` da fonte Clarigrafia (normal: ela
ainda não estava importada); depois disso o teste rápido fica limpo. Nessa pasta
também não existem o `export_presets.cfg` nem o hook do .exe (ficam fora do git): o
.exe só sai da pasta principal, onde o usuário testa cada branch antes de juntar.

**Gerar o .exe:** veja "Gerando o .exe" no README. O hook local
`.claude/hooks/auto_export.sh` (fora do git) gera o .exe e copia para os Downloads do
Windows no fim de cada resposta.

## Arquitetura

- `ui/splash.tscn` é a primeira cena (logo do Pereira Games); ela carrega
  `world/main.tscn`, cujo script é `world/world.gd`.
- **`world/world.gd` só monta e liga**: no `_ready()` cria cada módulo na ordem
  certa, passa a cada um só o que ele usa e conecta os sinais entre eles (HUD,
  mensagens). Não tem lógica de jogo. Os módulos:
  - `day_cycle.gd`: céu, sol, lua, névoa e relógio (`time_of_day`, `daylight`, `dusk`,
    `set_time()`, `clock_text()`, sinal `clock_changed`);
  - `sea.gd`: água e maré (`level()`), som das ondas, respingos, esteira, correnteza
    e o sinal `underwater_changed`;
  - `island_plan.gd`: o sorteador da ilha (`seed = 20261114`, `spot()`, áreas livres) e
    o que a montagem anota: `places` (para o `/tp`), `counts` (para o `/status`),
    poleiros e flores dos pássaros, obstáculos e formas do minimapa;
  - `landmarks.gd` (píer, cabana, farol, mansão da sereia, guarda-sol) e `scenery.gd`
    (palmeiras, pedras, arbustos com flores, corais, capim);
  - `shell_hunt.gd`: as conchas (placar, "plim", mensagens);
  - `soundscape.gd`: músicas (abertura, farol, sereia), eco do farol e limitador.
- **A ordem da montagem importa.** Construções, cenário, cardumes e conchas gastam o
  mesmo sorteador, nessa ordem: mudar a ordem (ou sortear algo a mais no meio) muda a
  ilha inteira. Quem se mexe a cada quadro (céu, mar) é montado antes da Claire e dos
  bichos, que leem a altura da água.
- **Não há autoloads, e ninguém recebe o `world`** (só o console, que é a ferramenta
  de teste e enxerga tudo por ele: `world.sea`, `world.day_cycle`, `world.shell_hunt`,
  `world.plan`...). Cada sistema recebe por atributo só o que usa e avisa por sinais:
  `player.sea`/`player.terrain`, `birds.setup(sea, day_cycle, terrain, ...)`,
  `mission.hud`/`mission.sea`/`mission.player`..., `minimap.player`/`minimap.mission`.
  Sistema novo: um arquivo novo, que recebe o que precisa no `world.gd` e fala com a
  tela por sinal (como `sea.message` e `shell_hunt.message` → `hud.show_message`).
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
- Números mágicos viram constantes com comentário (veja o topo de `day_cycle.gd` e `sea.gd`).
- Aleatoriedade com `RandomNumberGenerator` semeado quando o resultado precisa ser
  igual em toda partida (a ilha usa `seed = 20261114`).
- Prefira arquivos novos a inchar os grandes (`lighthouse_interior.gd`, `birds.gd` e
  `mission_albatross.gd` já passam de 1000 linhas). O `world.gd` só monta: lógica
  nova não entra nele.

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
