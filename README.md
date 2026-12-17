# Claire on the Sea 🏝️🧜‍♀️

**Claire on the Sea** é um projeto feito pela **Maria Clara com o papai**. 💛

É um jogo 3D de exploração numa ilha tropical. A Claire anda pela praia com o **Cebola**, o cachorro dela, sobe as colinas de capim, mergulha no mar azul, nada ao lado de tubarões mansos e procura conchas escondidas. Lá longe, no fundo do oceano, também há um segredo esperando para ser encontrado...

Quase tudo no jogo é feito por código: a ilha, o mar, o céu com nuvens, as palmeiras, os bichos, as casas e até os sons. Não há arquivos de áudio nem de cenário.

![A Claire](claire.jpg)

---

## O que tem no jogo

- **Logo do Pereira Games**: o jogo começa com a tela preta e uma vinheta grave (um ronco que nasce do silêncio e cresce até um "tum" fundo com um gongo e um acorde de ré, tudo gerado por código). Depois desse pico o logo de mármore acende no meio da tela, um brilho atravessa as letras e ele apaga de novo para o preto. Enquanto o logo está na tela, a ilha é montada por trás. Com a ilha pronta, qualquer tecla pula o logo.
- **Abertura**: depois do logo, a tela clareia do preto às 6h da manhã, com a Claire na praia olhando o farol e o sol nascendo no mar. No meio da tela aparece a frase "Uma nova aventura começa aqui..." e toca uma musiquinha misteriosa (acordes em ré menor e uma caixinha de música, tudo gerado por código). Dá para jogar desde o primeiro segundo.
- **O Cebola**, o cachorro preto de peito branco da Claire, começa a aventura com ela e vai junto para todo lado, um pouco à frente e à direita dela. Ele anda, trota quando ela anda e galopa quando ela corre, pula junto quando ela pula pertinho dele, nada quando ela entra no mar (ele fica na superfície) e sobe com ela no farol. Abana o rabo, olha para ela e, se ela fica parada um tempo, senta. Onde não cabe ao lado dela (parede, beira do píer, escada), ele vai atrás seguindo o caminho que ela fez; se ficar preso ou se perder, aparece de novo do lado dela.
- **A Charlotte**, uma vira-lata caramelo de coleira cinza, um pouquinho mais alta que o Cebola e bem mais magra, de pernas compridas, mora na frente do farol. Sozinha, ela passeia por ali: anda, fareja o chão, senta e fica olhando o movimento. Quando a Claire chega perto, ela vem correndo fazer **festinha**: pulinhos, fica em pé nas patas de trás pedindo carinho, dá uma voltinha, faz reverência (peito no chão e bumbum para cima, chamando para brincar) e solta latidinhos finos de alegria. Depois ela segue a Claire do lado esquerdo, e de vez em quando, com a Claire parada pertinho, faz festa de novo. Mas ela não sai de perto do farol: se a Claire vai para longe, ela para na beira, senta e fica olhando, e depois de um tempo volta a passear. Ela também não entra no mar (espera na beira da água) nem no farol (espera sentada do lado da porta e, se a Claire demorar lá dentro, faz festa quando ela sai).
- **Menu de pausa** no Esc (Continuar, Opções, Sobre, Sair). Os botões são tábuas de madeira velha, cada uma diferente (veios, nó, rachadura, pregos enferrujados com escorrido de ferrugem, manchas de sal, riscos e ponta lascada). Um "X" vermelho de mapa do tesouro, com a trilha tracejada, fica à esquerda da opção escolhida, e essa tábua acende com a borda dourada. Nas Opções dá para mudar volume, sensibilidade do mouse, inverter o mouse, tela cheia e a letra (caligrafia ou fácil de ler), e elas ficam salvas.
- **Letra de caligrafia antiga** em todos os textos (menos no console): a **Clarigrafia**, uma fonte feita só para o jogo a partir de uma amostra de alfabeto escrito a pena, em tinta preta. Por cima do jogo ela tem um contornozinho creme para não sumir no escuro.
- **Letra fácil de ler**, para quem está aprendendo a ler: em **Opções → Letra** (ou com `/fonte leitura` no console) todos os textos passam para a **Clarileitura**, de letras simples que não se confundem; clicando de novo (ou com `/fonte clarigrafia`) volta a caligrafia, que é a letra padrão. A escolha fica salva para as próximas vezes.
- **Uma ilha tropical** com praia, colinas de capim, palmeiras, pedras e arbustos (alguns com flores de hibisco), além de uma ilhota pequena ali perto.
- **Um píer de madeira** entrando no mar e um guarda-sol na praia onde a Claire começa.
- **Uma cabana estilo "Lagoa Azul"** perto do meio da ilha. Ela fica sobre palafitas, tem paredes de taquara e telhado de folhas de palmeira. Tem também varanda com rede e, dentro, cama de bambu, mesa de toco e cocos.
- **Um farol listrado de vermelho e branco** na beira da praia, à esquerda de quem olha o mar no começo. Dentro, uma escada caracol sobe três andares colada na parede, com janelinhas, corrimão e luminárias, e cada andar é um pedaço do esconderijo do velho Capitão Barba-Ruiva, pirata que virou faroleiro:
  - **Térreo, a taverna**: mesa feita de barril com garrafas vazias, uma vela acesa numa garrafa (a luz tremula), canecas, cartas, dados, moedas e o mapa do tesouro; barril de rum deitado com torneira, caixote de garrafas, balas de canhão, rolo de corda e âncora. Na parede ficam a velha **bandeira de caveira**, pregada com pregos enferrujados que escorreram ferrugem na lona. A lona cinza foi desbotada pelo sol e tem trama, vincos de quando ficou dobrada, escorridos de chuva, manchas de água do mar com linhas de sal, mofo e um remendo costurado. Ela tem furos de bala chamuscados (um na testa da caveira), um rasgo de sabre, um buraco podre, um canto queimado e a ponta esfarrapada em tiras com fios soltos. A caveira de olhar bravo tem a tinta rachada e descascando. É uma imagem só, com sombra e relevo, feita por `tools/make_flag.py`, e o **timão do navio do capitão**, grosso e pesado, com a tabuleta "Macacos Me Mordam". Ele tem aro de duas camadas de cambotas, cubo com cintas de ferro e fica preso por um mancal e uma placa aparafusada na parede. A madeira tem o veio seguindo cada peça e as marcas de tempo: cinza do sol e do sal, verniz descascando, rachaduras, cupim, mossas, riscos, latão esverdeado escorrido, ferrugem dos parafusos, punhos lustrados pelas mãos, um punho quebrado e lascado, um prego faltando, um grampo de ferro numa emenda e corda gasta no punho de cima. Do outro lado da porta ficam uma **carranca de macaco** entalhada e pintada de turquesa, numa prateleira, e uma mensagem numa garrafa.
  - **1º andar, a cabine do capitão**: rede listrada pendurada no teto com o chapéu de três pontas, escrivaninha com diário de bordo, pena e tinteiro, luneta, navio na garrafa e vela, um mapa preso na parede com um punhal, baú, botas e o **papagaio** (uma arara) no poleiro, que vira a cabeça para seguir a Claire e grita quando ela chega perto.
  - **2º andar, o paiol**: canhão apontado para a janelinha da escada, balas, barris de pólvora, um barril com sabres e remos, uma rede de pesca com boias de vidro caindo pelo vão da escada e o **baú do tesouro** aberto, cheio de ouro, com joias, um colar de pérolas e uma taça.
  - **Abandonado há muito tempo**: os três andares têm **teias de aranha** velhas e empoeiradas nos cantos do teto, embaixo dos degraus, nas janelinhas, no corrimão, na luminária, entre os raios do timão, na corda da rede e presas nos barris e baús, com fios soltos balançando no ar e uma **aranhazinha** por andar que desce e sobe no fio. Tem pó em cima de todos os móveis e acumulado no chão junto da parede, grãos de pó flutuando no ar, umidade escorrida embaixo das janelas, mofo no rodapé, reboco caído mostrando os tijolos, manchas de goteira no teto, folhas secas e areia que o vento trouxe pela porta, cogumelos num canto úmido, um ninho abandonado numa janelinha, tocos de vela derretidos, uma ampulheta parada, páginas do diário caídas no chão, uma garrafa quebrada e um buraco de rato.

  Garrafas esquecidas aparecem também em alguns degraus. Quando a Claire passa da porta para dentro, entra devagar uma **música de pirata** de fundo, feita só para o jogo e gerada por código: steel drum, flauta, marimba, baixo de reggae, órgão e bongôs em lá menor, com um eco de sala de pedra. Ela toca em todos os andares e na sala da lanterna, e some aos poucos quando a Claire sai para a varanda ou para a praia. Lá em cima fica a sala da lanterna, com a lente girando, e uma porta para a varanda circular com guarda-corpo, onde dá para andar em volta e ver a ilha toda. Pulando de frente para o guarda-corpo, a Claire passa por cima dele e despenca lá de cima até a areia. Quando o sol se põe, o farol acende os fachos e eles giram sobre o mar.
- **Missão "Albatrozes no Farol"**: um **"!" dourado** no minimapa marca o farol desde o começo do jogo. Quando a Claire sobe o último lance da escada, começa uma **cena**, com faixas pretas de cinema (Esc ou Enter pula):
  - ela termina de subir com o Cebola logo atrás;
  - os dois atravessam a sala da lanterna e saem na varanda, onde o Cebola senta ao lado dela;
  - por cima do ombro dela aparece um bando de **albatrozes-de-sobrancelha-negra** chegando do mar ("Albatrozes à vista!"). Eles querem fazer ninho no farol.

  Aí a Claire pega o **estilingue** e começa o **mini-jogo, em 3 ondas**. Ela fica parada na varanda, de frente para o mar, e a barra de dicas de controles de baixo some enquanto a missão dura:
  - **o mouse mira** e a câmera troca de ombro quando ela vira muito para a esquerda;
  - **clique ou Espaço atira** uma pedra;
  - **o botão direito aproxima** a vista.

  Os albatrozes rondam o farol planando. De tempos em tempos um mergulha com um **graveto** no bico até o **ninho** que eles começam no corrimão, à direita dela. Uma pedrada espanta o albatroz: voa um punhado de penas (penas curvas com haste e barbas, quase todas brancas e algumas cinzentas ou escuras, e penugem fofa) que rodopiam, descem balançando como folha, vão com a brisa e se desfazem; o Albatroz Mestre solta mais e maiores. Ele grita, larga o graveto e foge para o mar. Se o ninho ficar pronto, a Claire desmancha o ninho e a onda inteira recomeça. As ondas são estas:
  - **1ª onda**: 5 albatrozes, um mergulhando por vez;
  - **2ª onda**: 8 albatrozes, dois de cada vez, mais rápidos e fazendo zigue-zague;
  - **3ª onda**: 10 albatrozes, três de cada vez, e no fim o chefe, o **Albatroz Mestre**: bem maior que os outros, chega com tambores e um rugido, só desiste na quinta pedrada e, nas duas últimas, fica furioso (mais rápido, ziguezagueando mais e mergulhando com menos espera).

  O jogo tem **dois modos**:
  - **Fácil** (o padrão, pensado para uma criança de uns 8 anos):
    - a pedra é rápida e quase não cai, mas o estilingue tem **alcance de uns 45 m**: passando disso, a pedra perde a força e cai no mar;
    - quando a mira passa bem perto de um albatroz (até 1,5 m dele) que esteja a até uns 25 m, ela fica **dourada** e a pedra vai sozinha até ele, mirando onde ele vai estar. Clicar sem mirar não adianta;
    - dá para atirar a cada 0,7 s;
    - os albatrozes rondam mais perto e mais devagar, e são um pouco mais fáceis de acertar que no difícil;
    - o que vai mergulhar no ninho **brilha dourado** e ganha um **anel** na tela, ou uma **seta** na borda se estiver fora dela, e o **Cebola levanta e late** avisando;
    - o ninho fica pronto com **8 gravetos**, e o albatroz que entrega um graveto volta para o bando e depois traz outro: só a pedrada espanta de vez.
  - **Difícil** (`/missao dificil`): o jeito original, sem nenhuma ajuda. A pedra é mais lenta e cai, então é preciso mirar à frente do albatroz e um pouco acima. Eles rondam mais longe e mais rápido, e o ninho fica pronto com **5 gravetos**.

  Uma pedra que voa deixa um rastro claro. O quadro no canto de cima à direita mostra a onda, quantos albatrozes faltam e os gravetos do ninho. Depois da 3ª onda aparece **"Missão cumprida!"**, com o número de pedradas e acertos, e a Claire volta a andar livre.
- **20 conchas para coletar**, marcadas por fachos de luz. Cada uma toca um sininho.
- **O mar** com ondas, maré, espuma e mergulho. Embaixo d'água há corais, algas e cardumes de peixes coloridos.
- **Tubarões mansos** de 7 espécies, que só estão passeando.
- **Minimapa redondo** no canto de cima à esquerda, no estilo do GTA: mostra a ilha, a ilhota, o mar (mais escuro onde é fundo), o píer, a cabana e o farol. Ele gira junto com a câmera, a seta no meio é a Claire, o "N" na borda aponta o norte, e o zoom afasta quando ela corre ou sobe no farol. O contador de conchas fica logo abaixo dele.
- **Dia e noite de verdade**: um dia inteiro dura 1 hora. O jogo começa sempre às 6h, com o sol nascendo, e o sol se põe às 18h com o céu alaranjado, e de noite aparecem as estrelas, a lua e os fachos do farol girando. A hora fica no canto de cima à direita da tela.
- **Pássaros de 8 espécies**, cada uma com o seu jeito:
  - **Gaivotão**: voa em círculos sobre a praia e pousa nos postes do píer, no corrimão do farol, na areia ou boiando no mar.
  - **Tesourão** (fragata): plana lá no alto, quase sem bater as asas, com a cauda em forma de tesoura. O macho tem o papo vermelho e a fêmea, o peito branco.
  - **Atobá-marrom**: patrulha o mar e mergulha de cabeça para pescar. Depois boia um pouco e levanta voo de novo.
  - **Trinta-réis-real**: voa perto da costa, para no ar batendo as asas e pesca no raso.
  - **Garça-branca**: anda devagarinho no raso e dá botes com o bico. Se a Claire chega perto, voa para outro trecho da costa.
  - **Maçarico-branco**: anda em bando na beira d'água, correndo atrás das ondas. Com susto, o bando inteiro voa junto sobre o mar.
  - **Arara-vermelha**: vive em casal no alto das palmeiras e voa de uma para outra gritando.
  - **Beija-flor-tesoura**: para no ar na frente das flores dos arbustos e dispara de uma para outra.

  Cada espécie tem o seu canto. Na primeira vez que a Claire chega perto de uma delas, aparece o nome dela na tela. Quando escurece, os pássaros vão dormir (com a cabeça escondida nas costas) e acordam de manhã.
- **Um segredo no fundo do mar** (veja abaixo, se quiser estragar a surpresa 😉).

## Controles

| Tecla | O que faz |
|---|---|
| **W A S D** | andar / nadar |
| **Mouse** | olhar em volta |
| **Shift** | correr / nadar mais rápido |
| **Espaço** | pular (na água: subir; de frente para a grade da varanda do farol: pula por cima dela) |
| **Ctrl** | mergulhar |
| **Roda do mouse** | aproximar ou afastar a câmera |
| **Esc** | pausar (menu com Continuar, Opções, Sobre e Sair) |
| **F11** | liga ou desliga a tela cheia (o jogo sempre abre em tela cheia) |
| **'** (abaixo do Esc) ou **F1** | abrir e fechar o console |

Debaixo d'água a Claire boia devagar para cima. Para ficar lá embaixo, segure **Ctrl**.

## O console

Aperte **'** para abrir o console e digite os comandos com ou sem a barra (`/ajuda` ou `ajuda`). Para fechar, aperte **'** ou **Esc**.

| Comando | O que faz |
|---|---|
| `/ajuda` | lista os comandos |
| `/status [mundo\|claire\|cebola\|charlotte\|missao\|conchas\|tubaroes\|passaros\|peixes\|cenario]` | mostra detalhes do mundo (`/status garca` mostra só uma espécie de pássaro) |
| `/tp inicio \| pier \| ilhota \| centro \| casa \| farol \| cabine \| paiol \| varanda \| cebola \| charlotte` | leva a Claire para um lugar (ou para perto do Cebola ou da Charlotte) |
| `/missao [iniciar \| pular \| onda <1-3> \| fim-onda \| facil \| dificil \| cancelar]` | missão dos albatrozes: começa (com a cena), pula a cena, vai direto para uma onda, espanta todos da onda atual, troca o modo (no meio do jogo a onda recomeça) ou cancela (ela volta a ficar marcada no farol e recomeça quando a Claire sair do topo e subir de novo); sem nada, mostra como está |
| `/canto-da-sereia [liga \| desliga]` | marca no minimapa onde está a sereia (uma nota coral; quando ela está longe, a nota fica na borda apontando para ela) |
| `/cebola [vem \| senta]` | chama o Cebola para perto da Claire, ou manda ele sentar e esperar (ele volta a seguir quando ela se afasta) |
| `/charlotte [vem \| festa \| senta \| casa]` | a Charlotte: sem nada, mostra o que ela está fazendo; `vem` chama para perto da Claire, `festa` faz festinha agora, `senta` manda sentar e esperar, `casa` leva de volta para a frente do farol (menos `casa`, só funciona com a Claire perto do farol) |
| `/tp <x> <z>` ou `/tp concha [n]` ou `/tp tubarao [espécie]` ou `/tp passaro [espécie]` | leva a Claire para uma posição, concha, tubarão ou pássaro |
| `/criar tubarao <espécie> [n] \| passaro <espécie> [n] \| concha [n] \| cardume [n]` | cria coisas perto da Claire (`/criar arara`, `/criar gaivota 3` também valem) |
| `/remover tubaroes \| passaros [espécie] \| conchas \| peixes \| tudo` | tira coisas do mundo |
| `/coletar [n \| todas]` | coleta conchas |
| `/velocidade [claire\|tubaroes] <mult>` | deixa mais rápido ou mais devagar |
| `/pulo <mult>` | pulo mais alto |
| `/voar` | liga ou desliga o voo |
| `/hora [hh:mm]` | mostra ou muda a hora do jogo (`/hora 18` = pôr do sol); `/hora parar`, `/hora continuar`, `/hora dia <minutos>` muda quanto dura um dia |
| `/sol <elevação> [direção]` | põe o sol numa posição fixa e para o relógio (27 = dia, 0 = pôr do sol, -10 = noite) |
| `/mare <metros>` | muda o nível do mar |
| `/nevoa <mult>` | muda a névoa (0 = sem névoa) |
| `/tempo <escala>` | câmera lenta ou acelerada |
| `/fonte [clarigrafia \| leitura]` | troca a letra dos textos: a caligrafia (padrão) ou a fácil de ler; a escolha fica salva (sem nada, mostra qual está ligada) |
| `/limpar` | limpa o console |
| `/reiniciar` | recomeça o mundo do zero |

<details>
<summary><b>🧜‍♀️ O segredo do fundo do mar (spoiler!)</b></summary>

Bem longe da ilha, a uns 250 metros, mora uma **sereia** com cabelo ruivo, coroa dourada e cauda de escamas. Ao lado dela nada um **peixinho-palhaço**, que nunca a deixa sozinha.

Ela vive numa **mansão de conchas** no fundo do mar. A mansão tem cúpulas de madrepérola, torres em espiral e um pórtico de colunas. Dá para entrar nadando:

- no **salão**, com o trono de vieira e o lustre de pérolas;
- no **quarto**, com a cama de concha gigante;
- na **sala do tesouro**, cheia de moedas de ouro.

A cada partida a mansão aparece num **lugar diferente**. A única pista é uma **coluna de bolhas** que sobe da torre até a superfície.

Quando a Claire chega perto da sereia, toca um canto especial e aparece na tela: **"Você encontrou a sereia!!!"**

(Para ver no minimapa onde ela está: `/canto-da-sereia` no console. Para ir direto até ela: `/tp sereia`.)

</details>

## Como jogar

### No Windows

Basta abrir o **`ClaireOnTheSea.exe`**. É um arquivo único, sem instalação.

### Pelo Godot

1. Instale o [Godot 4.7](https://godotengine.org/) (versão padrão, não a .NET).
2. Abra o Godot, clique em **Importar** e escolha o arquivo `project.godot` desta pasta.
3. Aperte **F5** para jogar.

### Gerando o .exe

Com os modelos de exportação do Godot 4.7 instalados:

```sh
godot --headless --path . --export-release "Windows Desktop" build/ClaireOnTheSea.exe
python3 tools/fix_exe_icon.py build/ClaireOnTheSea.exe
```

O segundo comando corrige um defeito do Godot 4.7.2: ao trocar o ícone do .exe, ele
grava o grupo de ícones sem o nome `GODOT_ICON`, e a janela do jogo fica com o ícone
genérico do Windows na barra de tarefas.

## Como o projeto é organizado

```
world/      a ilha, o mar, o céu, os bichos, as casas e os sons
  world.gd          monta o mundo: cria cada parte abaixo e liga uma na outra
  day_cycle.gd      o céu, o sol, a lua, a névoa e o relógio do dia
  terrain.gd        o formato da ilha e do fundo do mar
  sea.gd            o mar: água, maré, barulho das ondas, respingos e correnteza
  island_plan.gd    o sorteio dos lugares (é o que faz a ilha sair sempre igual)
  landmarks.gd      onde ficam o píer, a cabana, o farol, a mansão da sereia e o guarda-sol
  scenery.gd        as palmeiras, pedras, arbustos com flores, corais e o capim
  shell_hunt.gd     a caça às conchas: espalhar, contar e o "plim"
  soundscape.gd     as músicas (abertura, farol e sereia) e o volume geral
  props.gd          palmeiras, pedras, píer, guarda-sol...
  hut.gd            a cabana "Lagoa Azul"
  lighthouse.gd     o farol (escada caracol, lanterna e varanda)
  lighthouse_interior.gd  o esconderijo pirata dentro do farol (móveis, tesouro, papagaio)
  lighthouse_decay.gd     o farol abandonado: teias, aranhas, pó, mofo, umidade e coisas largadas
  mission_albatross.gd    a missão do farol: a cena, as ondas, o estilingue, as pedras e o ninho
  albatross.gd      o albatroz da missão (a ficha do gaivotão mudada) e o jeito dele voar
  sharks.gd         os tubarões
  birds.gd          os pássaros: como cada espécie voa, pousa, come e dorme
  bird_species.gd   a ficha de cada espécie (forma, cores, asas, jeito de voar)
  bird_mesh.gd      monta o corpo, a cabeça, as asas e as pernas dos pássaros
  wildlife.gd       os cardumes
  shell.gd          as conchas
  mermaid.gd        a sereia e o peixinho
  mermaid_house.gd  a mansão da sereia
  audio_gen.gd      todos os sons, gerados por código
  *.gdshader        água, céu, capim, folhas, flores, pássaros, tubarões, cauda da sereia,
                    teias de aranha, pó e areia do farol
  textures/         imagens prontas (a bandeira pirata e o relevo dela)
player/     a Claire, o Cebola e a Charlotte
  player.gd         a Claire: andar, correr, pular, nadar e mergulhar
  claire_model.gd   o modelo dela, com esqueleto e animações feitos por código
  cebola.gd         o Cebola: onde ele fica, como segue a Claire, nado e pulinhos
  charlotte.gd      a Charlotte: passeio perto do farol, festa, seguir sem sair de lá
  dog_model.gd      o cachorro feito de uma malha só: esqueleto, pesos e animações
                    (passo, trote, galope, sentar, pular, nadar, farejar, reverência
                    e em pé) por código, iguais para os dois cachorros
  cebola_model.gd   onde fica cada parte do corpo do Cebola na malha dele (claire/cebola.glb)
  charlotte_model.gd  o mesmo para a Charlotte (claire/charlotte.glb)
  claire/           os modelos 3D (Claire, Cebola, Charlotte, carranca) e as fotos de referência
ui/         a tela (contador de conchas, mensagens), o minimapa (minimap.gd),
            a tela da missão (mission_hud.gd: faixas de cinema, mira, quadro da onda e anéis/setas do mergulho),
            o logo do Pereira Games (splash.gd + splash.tscn, a primeira cena;
            pereira-games-logo.jpeg e o brilho em logo.gdshader), a abertura (opening.gd), o console, o menu de pausa (pause_menu.gd),
            as opções salvas (settings.gd) e a letra dos textos
            (text_style.gd com fonts/Clarigrafia.ttf e a fácil de ler,
            fonts/Clarileitura.ttf, com a licença em Clarileitura-OFL.txt)
tools/      ferramentas (make_icon.gd gera o ícone; make_font.py gera a fonte
            Clarigrafia a partir de fonte_amostra.png; make_font_leitura.py gera
            a Clarileitura a partir da Andika em fonte/andika/; make_flag.py desenha a
            bandeira pirata em world/textures, com uma prévia em bandeira/)
            e tentativas antigas guardadas como referência
```

## Créditos

- **Feito por:** Maria Clara e o papai 💛 (com ajuda do Claude na programação)
- **Modelo da Claire e da sereia:** [Mini Characters](https://kenney.nl/assets/mini-characters), de **Kenney** (licença CC0), recolorido por código.
- **Letra fácil de ler (Clarileitura):** feita a partir da [Andika](https://software.sil.org/andika/), da **SIL International** (licença [SIL Open Font License 1.1](ui/fonts/Clarileitura-OFL.txt)); só ficaram os caracteres latinos, e as letras foram encolhidas para o tamanho da Clarigrafia.
- **Motor:** [Godot Engine](https://godotengine.org/)
