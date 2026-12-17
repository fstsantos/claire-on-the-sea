extends Node3D
## Monta o mundo: cria cada módulo, passa a ele só o que ele usa e liga os sinais
## entre eles. Não tem lógica de jogo: cada parte vive no seu módulo, e nenhum
## módulo conhece este arquivo (só o console, que enxerga tudo por aqui).
##
##   soundscape.gd     músicas (abertura, farol, sereia), eco do farol e limitador
##   day_cycle.gd      céu, sol, lua, névoa e relógio
##   terrain.gd        a ilha e o fundo do mar
##   sea.gd            água, maré, som das ondas, respingos e correnteza
##   island_plan.gd    sorteio dos lugares e o que a montagem anota para os outros
##   landmarks.gd      píer, cabana, farol, mansão da sereia e guarda-sol
##   scenery.gd        palmeiras, pedras, arbustos com flores, corais e capim
##   wildlife.gd, sharks.gd, birds.gd    peixes, tubarões e pássaros
##   shell_hunt.gd     as conchas
##   mission_albatross.gd                a missão do farol
##   player/           a Claire, o Cebola e a Charlotte (a vira-lata do farol)
##   ui/               HUD, minimapa, console, menu de pausa e abertura
##
## A ordem da montagem importa: construções, cenário, cardumes e conchas gastam,
## nessa ordem, o mesmo sorteador da planta da ilha (é isso que faz a ilha sair
## sempre igual); e quem se mexe a cada quadro (céu, mar) vem antes da Claire e
## dos bichos, que leem a altura da água.

const Soundscape := preload("res://world/soundscape.gd")
const DayCycle := preload("res://world/day_cycle.gd")
const Terrain := preload("res://world/terrain.gd")
const Sea := preload("res://world/sea.gd")
const IslandPlan := preload("res://world/island_plan.gd")
const Landmarks := preload("res://world/landmarks.gd")
const Scenery := preload("res://world/scenery.gd")
const Wildlife := preload("res://world/wildlife.gd")
const Sharks := preload("res://world/sharks.gd")
const Birds := preload("res://world/birds.gd")
const ShellHunt := preload("res://world/shell_hunt.gd")
const MissionAlbatross := preload("res://world/mission_albatross.gd")
const Hud := preload("res://ui/hud.gd")
const Console := preload("res://ui/console.gd")
const PauseMenu := preload("res://ui/pause_menu.gd")
const Opening := preload("res://ui/opening.gd")
const Minimap := preload("res://ui/minimap.gd")
const PlayerScene := preload("res://player/player.tscn")
const CebolaScript := preload("res://player/cebola.gd")
const CharlotteScript := preload("res://player/charlotte.gd")

## Inclinação da câmera no começo do jogo, em graus (positivo olha para cima).
const OPENING_PITCH := 8.0

var sound: Node
var day_cycle: Node3D
var terrain: StaticBody3D
var sea: Node3D
var plan: RefCounted
var landmarks: Node3D
var scenery: Node3D
var wildlife: Node3D
var sharks: Node3D
var birds: Node3D
var shell_hunt: Node3D
var hud: CanvasLayer
var minimap: Control
var player: CharacterBody3D
## O cachorro da Claire, que anda junto com ela.
var cebola: CharacterBody3D
## A vira-lata que mora na frente do farol.
var charlotte: CharacterBody3D
var console: CanvasLayer
var pause_menu: CanvasLayer
## Missão "Albatrozes no Farol" (mission_albatross.gd).
var mission: Node3D
## Atalhos para as construções que os outros usam.
var lighthouse: StaticBody3D
var mermaid: Node3D

## O logo do Pereira Games (ui/splash.gd) ainda está na tela: a abertura espera
## o start_opening().
var hold_opening := false
var _pending_opening: Node
var _map_image: Image


func _ready() -> void:
	# a música da abertura é composta numa thread enquanto a ilha é montada
	sound = Soundscape.new()
	sound.name = "Sons"
	add_child(sound)
	sound.start_opening_theme()

	day_cycle = DayCycle.new()
	day_cycle.name = "CeuERelogio"
	add_child(day_cycle)
	day_cycle.build()
	terrain = Terrain.new()
	terrain.name = "Terrain"
	add_child(terrain)
	terrain.build()
	sea = Sea.new()
	sea.name = "Mar"
	add_child(sea)
	sea.build(terrain)

	plan = IslandPlan.new(terrain)
	landmarks = Landmarks.new()
	landmarks.name = "Construcoes"
	add_child(landmarks)
	landmarks.build(plan, day_cycle.sun, sea.level())
	lighthouse = landmarks.lighthouse
	mermaid = landmarks.mermaid
	# o desenho do minimapa sai numa thread, enquanto o resto da ilha é montado
	var map_task := WorkerThreadPool.add_task(func() -> void: _map_image = Minimap.bake(terrain, plan.map_shapes))
	scenery = Scenery.new()
	scenery.name = "Cenario"
	add_child(scenery)
	scenery.build(plan)
	_build_animals()
	sound.build()

	hud = Hud.new()
	add_child(hud)
	WorkerThreadPool.wait_for_task_completion(map_task)
	minimap = Minimap.new()
	minimap.sea = sea
	minimap.mermaid = mermaid
	minimap.map_image = _map_image
	hud.add_child(minimap)
	hud.set_clock(day_cycle.clock_text())
	day_cycle.clock_changed.connect(hud.set_clock)
	sea.underwater_changed.connect(day_cycle.set_underwater)
	sea.underwater_changed.connect(hud.set_underwater)
	sea.message.connect(hud.show_message)
	sharks.spotted.connect(func(species: String) -> void: hud.show_message("%s — é manso, só está passeando" % species, 4.0))
	birds.spotted.connect(func(text: String) -> void: hud.show_message(text, 5.0))

	shell_hunt = ShellHunt.new()
	shell_hunt.name = "Conchas"
	add_child(shell_hunt)
	shell_hunt.count_changed.connect(hud.set_shells)
	shell_hunt.message.connect(hud.show_message)
	shell_hunt.build(plan, landmarks.pier_end)

	_build_player()

	console = Console.new()
	console.world = self
	add_child(console)

	# menu de pausa (Esc); também aplica as opções salvas
	pause_menu = PauseMenu.new()
	pause_menu.player = player
	add_child(pause_menu)

	# missão do farol (depois do console e do menu: o Esc da cena chega nela primeiro)
	mission = MissionAlbatross.new()
	mission.name = "MissaoAlbatrozes"
	mission.hud = hud
	mission.console = console
	mission.sea = sea
	mission.lighthouse = lighthouse
	mission.player = player
	mission.cebola = cebola
	add_child(mission)
	minimap.mission = mission

	# abertura: tela clareando, a frase no meio e a música
	var opening := Opening.new()
	opening.music = sound.opening_theme()
	opening.finished.connect(_on_opening_finished)
	# a música de dentro do farol é composta depois, com o jogo já rodando
	sound.start_lighthouse_theme()
	if hold_opening:
		_pending_opening = opening
	else:
		add_child(opening)


## Peixes, tubarões e pássaros.
func _build_animals() -> void:
	wildlife = Wildlife.new()
	wildlife.name = "Wildlife"
	add_child(wildlife)
	wildlife.populate(plan)

	sharks = Sharks.new()
	sharks.name = "Sharks"
	add_child(sharks)
	var shark_rng := RandomNumberGenerator.new()
	shark_rng.seed = 77
	sharks.populate(sea, terrain, shark_rng)

	birds = Birds.new()
	birds.name = "Birds"
	add_child(birds)
	birds.setup(sea, day_cycle, terrain, plan.perches, plan.flowers, plan.bird_obstacles)


## A Claire, os cachorros e quem precisa saber onde ela está.
func _build_player() -> void:
	player = PlayerScene.instantiate()
	player.sea = sea
	player.terrain = terrain
	player.position = landmarks.spawn + Vector3(0, 0.1, 0)
	player.spawn_point = player.position
	add_child(player)
	# camada 2: guarda-corpos e vidros do farol (a Claire bate neles, a câmera atravessa)
	player.collision_mask |= 2
	_face_lighthouse()

	# o Cebola começa a aventura junto: um pouco à frente e à direita dela
	cebola = CebolaScript.new()
	cebola.name = "Cebola"
	cebola.sea = sea
	cebola.terrain = terrain
	cebola.player = player
	add_child(cebola)
	cebola.come()

	# a Charlotte, a vira-lata que mora na frente do farol
	charlotte = CharlotteScript.new()
	charlotte.name = "Charlotte"
	charlotte.sea = sea
	charlotte.terrain = terrain
	charlotte.player = player
	charlotte.cebola = cebola
	charlotte.lighthouse = lighthouse
	add_child(charlotte)
	charlotte.go_home()

	sea.follow(player)
	sound.lighthouse = lighthouse
	sound.listener = player
	sharks.player = player
	birds.player = player
	minimap.player = player
	mermaid.player = player
	lighthouse.interior.player = player
	mermaid.found.connect(_on_mermaid_found)


## Começa a abertura que ficou esperando o logo sair.
func start_opening() -> void:
	if _pending_opening:
		add_child(_pending_opening)
		_pending_opening = null


## Começo do jogo: a Claire de frente para o farol e a câmera atrás dela, aberta
## um pouco para o lado do sol nascendo, para os dois aparecerem na tela.
## Câmera olhando um pouco para cima (o normal é 17° para baixo): o farol cabe
## inteiro e o horizonte desce, deixando o meio da tela livre para a frase da abertura.
func _face_lighthouse() -> void:
	var to_lighthouse := lighthouse.global_position - player.global_position
	var face := atan2(-to_lighthouse.x, -to_lighthouse.z)
	var to_sun: Vector3 = day_cycle.sun.basis.z
	var sun_yaw := atan2(-to_sun.x, -to_sun.z)
	player.pose(face, lerp_angle(face, sun_yaw, 0.45), OPENING_PITCH)


func _on_opening_finished() -> void:
	hud.show_message("Explore a ilha e encontre as %d conchas" % shell_hunt.total, 6.0)
	hud.show_hint()
	mission.announce()


func _on_mermaid_found() -> void:
	sound.play_mermaid_song()
	hud.show_big("Você encontrou a sereia!!!", 8.0)
