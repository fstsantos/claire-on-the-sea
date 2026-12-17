# Roteiro do Claire on the Sea

Este é o **jogo inteiro no papel**: o que ainda vai ser feito, em tarefas que um agente
consegue pegar sozinho. O que já existe está no `README.md`.

**Como usar:**
- A Maria Clara e o papai decidem a história e as ideias; cada ideia vira uma tarefa
  aqui, usando o modelo do fim do arquivo.
- Cada tarefa deve caber num branch próprio e não depender de outra que ainda não está
  pronta (se depender, escreva em **Depende de**).
- Quando a tarefa termina, o agente marca `[x]` no mesmo commit.
- Ideias marcadas com 💡 são **sugestões** a partir do que já está no jogo: troque,
  apague ou reescreva à vontade.

---

## A história

> ✏️ **Para escrever:** quem é a Claire, por que ela está na ilha e como a aventura
> termina. Algumas pistas que o jogo já deixou:
> - o **mapa do tesouro** na mesa da taverna do farol;
> - a **mensagem na garrafa** ao lado da carranca;
> - o **diário de bordo** do Capitão Barba-Ruiva e as páginas caídas no chão;
> - a **sereia**, que muda de lugar a cada partida;
> - as **20 conchas** espalhadas pela ilha (hoje elas não servem para nada).
>
> 💡 Uma ideia: o Capitão Barba-Ruiva escondeu o tesouro de verdade e deixou pistas
> pela ilha. Cada missão revela um pedaço do mapa; no fim, a sereia ajuda a Claire a
> achar o último pedaço no fundo do mar.

## Capítulos e missões

A ordem é a da história. Cada missão vira uma ou mais tarefas lá embaixo.

1. **Albatrozes no Farol** ✅ (já existe)
2. ✏️ ...
3. ✏️ ...
4. ✏️ ...
5. ✏️ Final: ...

---

## Tarefas

### Base técnica (fazer primeiro: deixa o trabalho em paralelo possível)

- [ ] **T1. Missões se montam sozinhas.**
  - **Objetivo:** criar uma missão nova sem mexer no `world.gd`, no console nem no
    minimapa.
  - **O que fazer:**
    - uma pasta `world/missions/` com as missões e a lista delas (num arquivo da própria
      pasta, para missão nova não mexer no `world.gd`); o `world.gd` percorre a lista
      no `_ready()` e monta cada uma;
    - cada missão continua recebendo por atributo só o que usa (hud, mar, Claire,
      Cebola, farol...), como hoje: **ninguém recebe o `world`** (veja "Arquitetura" no
      `CLAUDE.md`);
    - o minimapa mostra o "!" de todas as missões da lista (`marker_visible()` e
      `marker_position()`, que a missão dos albatrozes já tem);
    - cada missão diz os próprios comandos de console (nomes, uso, descrição e a função
      que roda), e o console registra os de todas;
    - mover `mission_albatross.gd` para esse formato sem mudar nada do que o jogador vê.
  - **Arquivos:** `world/world.gd`, `world/mission_albatross.gd` (vai para
    `world/missions/`), `ui/console.gd`, `ui/minimap.gd`.
  - **Pronto quando:** a missão dos albatrozes funciona igual (`/missao iniciar`,
    `/missao onda 3`, o "!" no minimapa e o aviso depois da abertura); uma missão nova
    precisa só de um arquivo em `world/missions/` e uma linha na lista; e o teste rápido
    do `CLAUDE.md` passa.

- [ ] **T2. Progresso salvo.**
  - **Objetivo:** fechar o jogo e continuar de onde parou.
  - **O que fazer:** salvar em `user://` quais missões terminaram, conchas coletadas e
    pedaços do mapa encontrados. Comando `/progresso [zerar]`.
  - **Depende de:** T1.
  - **Pronto quando:** terminar a missão dos albatrozes, sair e voltar mostra a missão
    concluída (sem o "!" no farol).

- [ ] **T3. Diário da Claire.**
  - **Objetivo:** um lugar para ver missões feitas, pistas achadas e conchas.
  - **O que fazer:** nova opção no menu de pausa, no estilo de papel velho das Opções.
  - **Depende de:** T2.

### Missões

- [ ] **M2. ✏️ Nome da missão**
  - 💡 Ideia: *A mensagem na garrafa*. A Claire abre a garrafa da taverna; é um bilhete
    do capitão com uma charada que leva até a cabana "Lagoa Azul", onde está o
    primeiro pedaço do mapa.

- [ ] **M3. ✏️ Nome da missão**
  - 💡 Ideia: *O papagaio fofoqueiro*. A arara da cabine do capitão foge e repete
    pedaços de uma frase. A Claire segue o voo dela pela ilha juntando as palavras.

- [ ] **M4. ✏️ Nome da missão**
  - 💡 Ideia: *O faro do Cebola*. O Cebola fareja algo enterrado na ilhota; a Claire
    nada até lá e cava nos lugares que ele indica (mini-jogo de "quente ou frio").

- [ ] **M5. ✏️ Nome da missão**
  - 💡 Ideia: *O colar da sereia*. A sereia perdeu as pérolas do colar; as 20 conchas
    passam a ter uma pérola dentro, e devolver o colar abre a sala secreta da mansão.

### Ilha e mundo

- [ ] **W1. ✏️** 💡 Barquinho a remo no píer para ir até a ilhota e mais longe.
- [ ] **W2. ✏️** 💡 Tartarugas marinhas botando ovos na praia à noite.
- [ ] **W3. ✏️** 💡 Chuva e tempestade de vez em quando (com trovão gerado por código).

### Claire e Cebola

- [ ] **C1. ✏️** 💡 O Cebola busca graveto: a Claire joga e ele traz de volta.
- [ ] **C2. ✏️** 💡 Roupas da Claire (chapéu de pirata do capitão, coroa da sereia)
  ganhas nas missões.

### Som e música

- [ ] **S1. ✏️** 💡 Música da mansão da sereia (harpa e sininhos debaixo d'água).

---

## Modelo de tarefa

Copie, cole na seção certa e preencha. Quanto mais claro o **Pronto quando**, melhor o
agente trabalha sozinho.

```markdown
- [ ] **X0. Nome curto.**
  - **Objetivo:** o que a Claire (ou quem joga) consegue fazer depois disso.
  - **Como é no jogo:** o passo a passo que quem joga vê e ouve.
  - **Fácil / Difícil:** o que muda entre os modos (se for missão).
  - **Comandos de console:** para testar sem jogar tudo (ex.: `/tp ...`, `/missao ...`).
  - **Arquivos:** onde mexer (arquivos novos de preferência).
  - **Depende de:** outras tarefas que precisam estar prontas antes.
  - **Pronto quando:** como saber que terminou.
```
