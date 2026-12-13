extends Node3D
## Missão "Albatrozes no Farol": marcada no minimapa (o "!" dourado no farol),
## começa quando a Claire chega ao último lance da escada.
##
## Cena: a câmera vai atrás e abaixo dela na escada, ela termina de subir com o
## Cebola logo atrás, os dois atravessam a sala da lanterna e saem na varanda; o
## Cebola senta à direita dela e, por cima do ombro dela, se vê o bando de
## albatrozes chegando do mar. Esc pula a cena.
##
## Mini-jogo, em 3 ondas: a Claire fica na varanda com um estilingue (o mouse
## mira, o clique esquerdo ou o Espaço atira, o botão direito aproxima a vista).
## Os albatrozes rondam o farol e, de tempos em tempos, um mergulha com um graveto
## no bico até o ninho que eles começam no corrimão da varanda, à direita dela.
## Uma pedrada espanta o albatroz (ele larga o graveto e foge para o mar). Se o
## ninho ficar pronto (8 gravetos no fácil, 5 no difícil), a onda recomeça; cada
## onda começa sem ninho. Na 3ª onda, depois dos outros, vem o chefe, o Albatroz
## Mestre (BOSS_*): bem maior, chega com tambores e um rugido, só desiste na 5ª
## pedrada e, nas duas últimas, fica furioso (mais rápido, ziguezagueando mais e
## mergulhando com menos espera). Depois da 3ª onda a missão termina e a Claire
## fica livre.
##
## Dois modos (MODES; o console troca com /missao facil ou /missao dificil):
##   fácil (o padrão, pensado para criança): a pedra é rápida e quase não cai e vai
##     sozinha até o albatroz que estiver perto da mira (a mira fica dourada); os
##     albatrozes rondam mais perto, mais devagar e com o corpo mais fácil de
##     acertar; o que vai mergulhar no ninho brilha, ganha um anel na tela (ou uma
##     seta na borda, se estiver fora dela) e o Cebola late avisando.
##   difícil: o jeito original, sem nenhuma ajuda.

const Albatross := preload("res://world/albatross.gd")
const AudioGen := preload("res://world/audio_gen.gd")
const LH := preload("res://world/lighthouse.gd")
const MissionHud := preload("res://ui/mission_hud.gd")

enum { AVAILABLE, CUTSCENE, PLAYING, BETWEEN, FAILED, DONE }
const STATE_NAMES := ["disponível", "na cena", "jogando", "entre ondas", "falhou (recomeçando)", "concluída"]

const TITLE := "Albatrozes no Farol"
## Os modos: velocidade e queda da pedra, tempo para recarregar (s), alcance (m:
## passando dele a pedra perde a força e cai no mar, sem acertar), ajuda da
## mira (a pedra vai até o albatroz que passa a até assist_r metros da linha da
## mira, se ele estiver a até assist_max metros; assist_r 0 = sem ajuda) e quanto
## ela vira por segundo, raio de acerto dos albatrozes longe, distância, altura e
## raio do círculo em que eles rondam, velocidade e zigue-zague (vezes os das
## ondas), gravetos para o ninho ficar pronto e o aviso do mergulho (brilho, anel
## e latido).
const MODES := {
	"facil": {"name": "fácil", "stone_speed": 125.0, "gravity": 1.5, "reload": 0.7, "range": 45.0,
		"assist_r": 1.5, "assist_max": 25.0, "homing": 8.0, "hit_radius": 1.5,
		"dist": [18.0, 28.0], "height": [0.0, 8.0], "orbit": [5.0, 8.0], "speed": 0.75, "weave": 0.6,
		"boss_dist": 24.0, "boss_orbit": 9.0, "nest_max": 8, "warn": true},
	"dificil": {"name": "difícil", "stone_speed": 55.0, "gravity": 6.0, "reload": 0.45, "range": 1000.0,
		"assist_r": 0.0, "assist_max": 0.0, "homing": 0.0, "hit_radius": 1.3,
		"dist": [32.0, 50.0], "height": [-2.0, 11.0], "orbit": [6.0, 10.0], "speed": 1.0, "weave": 1.0,
		"boss_dist": 38.0, "boss_orbit": 12.0, "nest_max": 5, "warn": false},
}
## Cada onda: quantos albatrozes, quantos mergulham ao mesmo tempo, intervalo
## entre um mergulho e outro (s), velocidade (m/s), zigue-zague (m) e se o
## Albatroz Mestre vem no fim.
const WAVES := [
	{"count": 5, "attackers": 1, "gap": [2.6, 4.0], "speed": 10.0, "weave": 0.0, "boss": false},
	{"count": 8, "attackers": 2, "gap": [1.8, 3.0], "speed": 12.0, "weave": 2.5, "boss": false},
	{"count": 10, "attackers": 3, "gap": [1.3, 2.3], "speed": 13.5, "weave": 4.0, "boss": true},
]
## O chefe da 3ª onda: nome, tamanho (vezes o de um albatroz comum), tamanho da
## área de acerto (menor que o do corpo: senão, por ser maior, ele ficaria mais
## fácil de acertar), pedradas que aguenta e com quantas restando ele fica
## furioso; furioso, a velocidade e o zigue-zague crescem BOSS_FURY vezes.
const BOSS_NAME := "Albatroz Mestre"
const BOSS_SIZE := 2.4
const BOSS_HIT_SIZE := 1.8
const BOSS_HP := 5
const BOSS_FURY_HP := 2
const BOSS_FURY := 1.25
## Ele vem do mar a BOSS_ARRIVE_SPEED m/s (os outros, 10 a 13,5), para não dar
## tempo de acertá-lo antes de começar a rondar, e freia nos últimos
## BOSS_ARRIVE_BRAKE metros; volta assim também depois de deixar um graveto.
const BOSS_ARRIVE_SPEED := 32.0
const BOSS_ARRIVE_BRAKE := 30.0
## Quanto tempo (s) ele plana antes de poder mergulhar de novo; os outros, 1,5 s.
const BOSS_PATIENCE := 1.0
const BOSS_FURY_PATIENCE := 0.6

## Rastro da pedra (metros, no máximo).
const STREAK := 2.4
## Camadas em que a pedra bate: cenário e paredes (1); passa pelos guarda-corpos e vidros (2).
const STONE_MASK := 1

## Lugares na varanda (ângulo em graus no sistema do farol e raio): a Claire de
## frente para o mar (a porta da lanterna fica em 90°) e o Cebola à direita dela.
## Os ângulos crescem para a direita dela.
const CLAIRE_R := 4.4
const CLAIRE_A := 90.0
const CEBOLA_A := 99.0
const CEBOLA_R := 4.3
## O ninho: em cima do corrimão, à direita dela (uns 1,3 m), passando o Cebola;
## fica à vista na mira, que é por cima do ombro direito.
const NEST_A := 106.0
const NEST_R := 4.75
const NEST_Y := 1.17
## Caminho da cena: o último lance da escada desde STAIR_FROM°, a sala da
## lanterna em volta da lente (raio DECK_R) até a porta e a varanda.
const STAIR_FROM := 165.0
const STAIR_R := 2.375
const DECK_R := 2.45
const DOOR_R := 3.4
const CUT_SPEED := 2.3
const CEBOLA_LAG := 1.3
## Tempos da cena (s): troca para a varanda, para o ombro dela olhando o mar,
## começo da passagem para a câmera do jogo e o fim.
const SHOT_GALLERY := 3.4
const SHOT_SEA := 7.4
const SHOT_BLEND := 11.8
const CUT_END := 13.0

var world: Node3D
var state := AVAILABLE
## Onda atual (0, 1 ou 2), gravetos no ninho, pedradas e acertos.
var wave := 0
var nest := 0
## "facil" ou "dificil" (chaves de MODES).
var difficulty := "facil"
## Cópia de MODES que vale no jogo (os testes ajustam os números nela).
var modes: Dictionary = MODES.duplicate(true)
var shots := 0
var hits := 0

var _lh: Node3D
var _player: CharacterBody3D
var _cebola: CharacterBody3D
var _hud: CanvasLayer
var _cam: Camera3D
var _t := 0.0
var _announce := -1.0
## Depois de cancelar lá em cima, a missão só volta a começar quando a Claire sair
## do topo e subir de novo (senão recomeçava na hora).
var _armed := true
var _claire_path := PackedVector3Array()
var _claire_s := PackedFloat32Array()
var _cebola_path := PackedVector3Array()
var _cebola_s := PackedFloat32Array()
var _stairs_len := 0.0
var _cam_look := Vector3.ZERO
var _blend_from := Transform3D()
var _blend_fov := 60.0
var _birds: Array = []
var _stones: Array = []
var _reload := 0.0
var _pull := 0.0
var _attack_timer := 0.0
var _to_spawn := 0
var _boss_pending := false
var _boss: Node3D
var _boss_furious := false
var _call_timer := 2.0
var _release := -1.0
var _slingshot: Node3D
var _pouch: Node3D
var _bands: Array[MeshInstance3D] = []
var _prongs: Array[Vector3] = []
var _stone_mesh: SphereMesh
var _feathers: CPUParticles3D
var _nest_node: Node3D
var _twig_mat: StandardMaterial3D
var _snap: AudioStreamPlayer
var _thud: AudioStreamPlayer
var _voices: Array[AudioStreamPlayer3D] = []
var _voice_i := 0
var _call: AudioStream
var _squawk: AudioStream
## Sons do Albatroz Mestre, feitos numa thread enquanto o jogo começa (levam uns
## 0,4 s); _boss_sounds() espera por eles na primeira vez que são usados.
var _master_roar: AudioStream
var _master_arrival: AudioStreamPlayer
var _boss_task := -1
var _boss_arrival_wav: AudioStreamWAV
var _boss_roar_wavs: Array[AudioStreamWAV] = []
var _bird_meshes: Dictionary
var _streak_mesh: CylinderMesh
var _glow_mat: StandardMaterial3D
var _bark: AudioStreamPlayer
var _bark_t := 0.0
var _bark_bird: Node3D
var _told_bark := false


func _ready() -> void:
	_lh = world.lighthouse
	_player = world.player
	_cebola = world.cebola
	_hud = MissionHud.new()
	add_child(_hud)
	_cam = Camera3D.new()
	_cam.name = "CameraDaCena"
	_cam.fov = 55.0
	_cam.far = 3000.0
	add_child(_cam)
	_build_paths()
	_bird_meshes = Albatross.build_meshes()
	_build_slingshot()
	_build_effects()
	_build_nest()


# --- geometria do farol ---

## Ponto no sistema do farol (ângulo em graus, raio, altura acima da base) no mundo.
func _lw(a_deg: float, r: float, y: float) -> Vector3:
	var a := deg_to_rad(a_deg)
	return _lh.to_global(Vector3(cos(a) * r, y, sin(a) * r))


## As regras do modo atual (MODES).
func mode() -> Dictionary:
	return modes[difficulty]


func nest_max() -> int:
	return mode().nest_max


## Direção do mar (para fora da porta da varanda), no chão.
func sea_dir() -> Vector3:
	var d: Vector3 = _lh.global_basis.z
	d.y = 0.0
	return d.normalized()


func _sea_yaw() -> float:
	var d := sea_dir()
	return atan2(-d.x, -d.z)


## Centro da lanterna (os albatrozes fogem para longe dela).
func lantern_point() -> Vector3:
	return _lh.to_global(Vector3(0.0, LH.TOP_Y + 1.6, 0.0))


func nest_point() -> Vector3:
	return _lw(NEST_A, NEST_R, LH.TOP_Y + NEST_Y)


func claire_spot() -> Vector3:
	return _lw(CLAIRE_A, CLAIRE_R, LH.TOP_Y)


func cebola_spot() -> Vector3:
	return _lw(CEBOLA_A, CEBOLA_R, LH.TOP_Y)


## Para o minimapa: onde fica o "!" e se ele aparece.
func marker_visible() -> bool:
	return state == AVAILABLE


func marker_position() -> Vector3:
	return _lh.global_position


func _build_paths() -> void:
	var pts := PackedVector3Array()
	var a := STAIR_FROM
	while a < 360.0:
		pts.append(_lw(a, STAIR_R, LH.FLOOR_H * 2.0 + LH.FLOOR_H * a / 360.0))
		a += 4.0
	pts.append(_lw(360.0, STAIR_R, LH.TOP_Y))
	var stairs := pts.size()
	a = 6.0
	while a < 90.0:
		pts.append(_lw(a, DECK_R, LH.TOP_Y))
		a += 6.0
	pts.append(_lw(90.0, DECK_R, LH.TOP_Y))
	pts.append(_lw(90.0, DOOR_R, LH.TOP_Y))
	var common := pts.duplicate()
	pts.append(claire_spot())
	_claire_path = pts
	_claire_s = _lengths(pts)
	_stairs_len = _claire_s[stairs - 1]
	common.append(_lw(97.0, 3.9, LH.TOP_Y))
	common.append(cebola_spot())
	_cebola_path = common
	_cebola_s = _lengths(common)


func _lengths(pts: PackedVector3Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(pts.size())
	for i in range(1, pts.size()):
		out[i] = out[i - 1] + pts[i].distance_to(pts[i - 1])
	return out


## Ponto e direção do caminho na distância s.
func _along(pts: PackedVector3Array, lens: PackedFloat32Array, s: float) -> Array:
	s = clampf(s, 0.0, lens[lens.size() - 1])
	var i := 1
	while i < lens.size() - 1 and lens[i] < s:
		i += 1
	var seg := maxf(lens[i] - lens[i - 1], 0.0001)
	var p := pts[i - 1].lerp(pts[i], (s - lens[i - 1]) / seg)
	return [p, (pts[i] - pts[i - 1]).normalized()]


# --- estilingue, pedras, penas e sons ---

func _build_slingshot() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.29, 0.16)
	wood.roughness = 0.8
	var band := StandardMaterial3D.new()
	band.albedo_color = Color(0.55, 0.12, 0.1)
	band.roughness = 0.6
	var leather := StandardMaterial3D.new()
	leather.albedo_color = Color(0.28, 0.17, 0.1)
	# fica no meio das mãos dela, virado para onde a mira aponta (o cabo para
	# baixo, a forquilha para cima e a bolsinha puxada para trás, para o rosto)
	_slingshot = Node3D.new()
	_slingshot.name = "Estilingue"
	_slingshot.top_level = true
	_slingshot.visible = false
	add_child(_slingshot)
	_slingshot.add_child(_rod(Vector3(0, -0.09, 0), Vector3(0, 0.05, 0), 0.018, wood))
	_prongs = [Vector3(-0.055, 0.15, 0.0), Vector3(0.055, 0.15, 0.0)]
	for tip in _prongs:
		_slingshot.add_child(_rod(Vector3(0, 0.04, 0), tip, 0.013, wood))
	_pouch = Node3D.new()
	_slingshot.add_child(_pouch)
	var pm := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.05, 0.03, 0.025)
	box.material = leather
	pm.mesh = box
	_pouch.add_child(pm)
	for i in 2:
		var b := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.004
		cyl.bottom_radius = 0.004
		cyl.height = 1.0
		cyl.radial_segments = 5
		cyl.rings = 1
		cyl.material = band
		b.mesh = cyl
		_slingshot.add_child(b)
		_bands.append(b)
	_stone_mesh = SphereMesh.new()
	_stone_mesh.radius = 0.06
	_stone_mesh.height = 0.1
	_stone_mesh.radial_segments = 7
	_stone_mesh.rings = 4
	var rock := StandardMaterial3D.new()
	rock.albedo_color = Color(0.48, 0.46, 0.43)
	rock.roughness = 1.0
	_stone_mesh.material = rock
	# rastro: um risco claro que afina para trás (o Y do cilindro vira o +Z da pedra)
	_streak_mesh = CylinderMesh.new()
	_streak_mesh.top_radius = 0.0
	_streak_mesh.bottom_radius = 0.05
	_streak_mesh.height = 1.0
	_streak_mesh.radial_segments = 5
	_streak_mesh.rings = 1
	var streak := StandardMaterial3D.new()
	streak.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streak.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	streak.albedo_color = Color(1.0, 0.98, 0.92, 0.55)
	streak.cull_mode = BaseMaterial3D.CULL_DISABLED
	_streak_mesh.material = streak


## Bastão entre dois pontos (cabo, forquilha).
func _rod(a: Vector3, b: Vector3, r: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r * 0.85
	cyl.bottom_radius = r
	cyl.height = a.distance_to(b)
	cyl.radial_segments = 6
	cyl.rings = 1
	cyl.material = mat
	mi.mesh = cyl
	mi.position = (a + b) * 0.5
	mi.basis = _basis_along(b - a)
	return mi


## Base com o Y apontando para d (um cilindro do Godot fica em pé no Y).
func _basis_along(d: Vector3) -> Basis:
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD)
	if x.length_squared() < 0.001:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	return Basis(x, y, x.cross(y).normalized() * -1.0).orthonormalized()


## O estilingue na mão direita dela, apontado para a mira; a bolsinha puxada
## pela mão esquerda (pull de 0 a 1) e os elásticos até ela.
func _update_slingshot() -> void:
	var model: Node3D = _player.model
	var cam: Camera3D = _player.camera_rig.camera
	var fwd := -cam.global_basis.z
	var grip: Vector3 = model.hand_position(0)
	_slingshot.global_transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), grip + Vector3.DOWN * 0.04)
	var rest := Vector3(0.0, 0.15, 0.03)
	var pulled := _slingshot.to_local(model.hand_position(1))
	pulled.z = maxf(pulled.z, 0.1)
	_pouch.position = rest.lerp(pulled, _pull)
	for i in 2:
		var a := _prongs[i]
		var b := _pouch.position + Vector3((i * 2.0 - 1.0) * 0.022, 0.0, 0.0)
		_bands[i].position = (a + b) * 0.5
		_bands[i].basis = _basis_along(b - a)
		_bands[i].scale = Vector3(1.0, a.distance_to(b), 1.0)


## O ninho começa vazio; cada graveto entregue põe mais uns gravetinhos nele,
## em anéis cada vez mais largos e altos (uma tigela de gravetos).
func _build_nest() -> void:
	_twig_mat = StandardMaterial3D.new()
	_twig_mat.albedo_color = Color(0.4, 0.28, 0.16)
	_twig_mat.roughness = 0.95
	_nest_node = Node3D.new()
	_nest_node.name = "Ninho"
	add_child(_nest_node)
	_nest_node.global_position = nest_point()


func _grow_nest(level: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = level * 7919
	var step := 5.0 / nest_max()
	var ring := 0.1 + level * 0.05 * step
	for i in 7:
		var a := TAU * (i + rng.randf()) / 7.0
		var len := rng.randf_range(0.22, 0.34)
		var stick := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.008
		cyl.bottom_radius = 0.011
		cyl.height = len
		cyl.radial_segments = 4
		cyl.rings = 1
		cyl.material = _twig_mat
		stick.mesh = cyl
		# deitado, tangente ao anel, um pouco torto
		stick.position = Vector3(cos(a) * ring, 0.02 + level * 0.025 * step + rng.randf() * 0.02, sin(a) * ring)
		stick.rotation = Vector3(rng.randf_range(-0.3, 0.3), -a, PI * 0.5 + rng.randf_range(-0.25, 0.25))
		_nest_node.add_child(stick)


func _clear_nest() -> void:
	for c in _nest_node.get_children():
		c.queue_free()


func _build_effects() -> void:
	_feathers = CPUParticles3D.new()
	_feathers.emitting = false
	_feathers.one_shot = true
	_feathers.amount = 40
	_feathers.lifetime = 2.2
	_feathers.explosiveness = 0.95
	_feathers.spread = 180.0
	_feathers.initial_velocity_min = 3.0
	_feathers.initial_velocity_max = 8.0
	_feathers.gravity = Vector3(0, -1.6, 0)
	_feathers.damping_min = 1.5
	_feathers.damping_max = 3.0
	_feathers.angular_velocity_min = -360.0
	_feathers.angular_velocity_max = 360.0
	_feathers.scale_amount_min = 0.6
	_feathers.scale_amount_max = 1.3
	var quad := QuadMesh.new()
	quad.size = Vector2(0.4, 0.13)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.97, 0.97, 0.95)
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = fm
	_feathers.mesh = quad
	_feathers.color = Color(1, 1, 1)
	add_child(_feathers)
	# várias versões de cada voz, sorteadas sem repetir a anterior (a altura já
	# varia em _voice)
	var calls := AudioStreamRandomizer.new()
	for v in AudioGen.ALBATROSS_CALLS:
		calls.add_stream(-1, AudioGen.albatross_call(v))
	calls.random_volume_offset_db = 1.5
	_call = calls
	var squawks := AudioStreamRandomizer.new()
	for v in AudioGen.ALBATROSS_SQUAWKS:
		squawks.add_stream(-1, AudioGen.albatross_squawk(v))
	_squawk = squawks
	# a chegada do Albatroz Mestre toca sem posição (vale para a tela toda), forte
	# mas sem passar do máximo (com +4 dB o pico chegava a 1,3 e estourava)
	_master_arrival = AudioStreamPlayer.new()
	_master_arrival.volume_db = 1.0
	add_child(_master_arrival)
	_boss_task = WorkerThreadPool.add_task(func() -> void:
		_boss_arrival_wav = AudioGen.albatross_master_arrival()
		for v in AudioGen.MASTER_ROARS:
			_boss_roar_wavs.append(AudioGen.albatross_master_roar(v)))
	_snap = AudioStreamPlayer.new()
	# várias versões do tiro, sorteadas (sem repetir a anterior), com a altura e o
	# volume variando um pouco a cada vez
	var shots := AudioStreamRandomizer.new()
	for v in AudioGen.SLINGSHOT_VARIANTS:
		shots.add_stream(-1, AudioGen.slingshot_snap(v))
	shots.random_pitch = 1.06
	shots.random_volume_offset_db = 1.5
	_snap.stream = shots
	_snap.volume_db = -6.0
	add_child(_snap)
	_thud = AudioStreamPlayer.new()
	_thud.stream = AudioGen.stone_hit()
	_thud.volume_db = -4.0
	add_child(_thud)
	_bark = AudioStreamPlayer.new()
	_bark.stream = AudioGen.dog_bark()
	_bark.volume_db = -5.0
	add_child(_bark)
	# brilho dourado, pulsando, no albatroz que vai mergulhar (modo fácil)
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow_mat.albedo_color = Color(1.0, 0.78, 0.2, 0.5)
	for i in 4:
		var v := AudioStreamPlayer3D.new()
		v.unit_size = 14.0
		v.max_distance = 160.0
		add_child(v)
		_voices.append(v)


func _voice(stream: AudioStream, at: Vector3, db: float, pitch := 1.0) -> void:
	var v := _voices[_voice_i]
	_voice_i = (_voice_i + 1) % _voices.size()
	v.stream = stream
	v.global_position = at
	v.volume_db = db
	v.pitch_scale = pitch * randf_range(0.92, 1.08)
	v.play()


# --- andamento ---

## Chamado no fim da abertura: avisa da missão um pouco depois da mensagem das conchas.
func announce() -> void:
	_announce = 7.0


func _process(delta: float) -> void:
	if _announce > 0.0:
		_announce -= delta
		if _announce <= 0.0 and state == AVAILABLE:
			world.hud.show_message("Nova missão no farol: suba até o topo! (o ! dourado no mapa)", 7.0)
	match state:
		AVAILABLE:
			if not _armed:
				_armed = not _reached_top()
			elif _reached_top():
				start()
		CUTSCENE:
			_cutscene(delta)
		PLAYING, BETWEEN, FAILED:
			_play(delta)
		DONE:
			_t += delta
			if _release > 0.0:
				# segura o estilingue mais um pouco, vendo os últimos irem embora
				_player.global_position = claire_spot()
				_hold_slingshot(delta)
				_release -= delta
				if _release <= 0.0:
					_free_claire()
			else:
				_player.model.aim = move_toward(_player.model.aim, 0.0, delta * 2.0)
	_glow_mat.albedo_color.a = 0.42 + 0.22 * sin(Time.get_ticks_msec() * 0.009)
	_update_birds(delta)
	_update_stones(delta)


## A Claire chegou ao último lance da escada (um terço dele acima do paiol, alto
## demais para um pulo no piso) ou já está lá em cima.
func _reached_top() -> bool:
	var local: Vector3 = _lh.to_local(_player.global_position)
	var r := Vector2(local.x, local.z).length()
	if local.y > LH.FLOOR_H * 2.0 + 1.6 and local.y < LH.TOP_Y + 4.0 and r < LH.R_IN:
		return true
	return local.y > LH.TOP_Y - 0.5 and local.y < LH.TOP_Y + 4.0 and r < LH.GALLERY_R + 0.3


func start() -> void:
	_clear_birds()
	_clear_nest()
	state = CUTSCENE
	_t = 0.0
	wave = 0
	nest = 0
	shots = 0
	hits = 0
	_bark_t = 0.0
	_told_bark = false
	_player.flying = false
	_player.swimming = false
	_player.velocity = Vector3.ZERO
	_player.scripted = true
	_cebola.scripted = true
	_cebola.scripted_sit = false
	_cebola.stay = false
	world.hud.visible = false
	world.hud.hide_hint = true
	_hud.cinematic(true)
	_cam.fov = 55.0
	_cam.make_current()
	_spawn_wave(0, 100.0)
	_cutscene(0.0)


# --- cena ---

func _cutscene(delta: float) -> void:
	_t += delta
	var total := _claire_s[_claire_s.size() - 1]
	var s := minf(CEBOLA_LAG + _t * CUT_SPEED, total)
	var c: Array = _along(_claire_path, _claire_s, s)
	_player.global_position = c[0]
	var walking := s < total - 0.01
	_player.scripted_speed = CUT_SPEED if walking else 0.0
	var face := atan2(-c[1].x, -c[1].z) if walking else _sea_yaw()
	_player.model.rotation.y = lerp_angle(_player.model.rotation.y, face, 1.0 if _t == 0.0 else minf(10.0 * delta, 1.0))

	var cs := minf(_t * CUT_SPEED, _cebola_s[_cebola_s.size() - 1])
	var d: Array = _along(_cebola_path, _cebola_s, cs)
	_cebola.global_position = d[0]
	var dog_walking := cs < _cebola_s[_cebola_s.size() - 1] - 0.01
	_cebola.scripted_speed = CUT_SPEED if dog_walking else 0.0
	_cebola.scripted_sit = not dog_walking and _t > 7.0
	var dog_face := atan2(-d[1].x, -d[1].z) if dog_walking else _sea_yaw() + 0.35
	_cebola.model.rotation.y = lerp_angle(_cebola.model.rotation.y, dog_face, 1.0 if _t == 0.0 else minf(8.0 * delta, 1.0))
	_cebola.scripted_look = _player.global_position + Vector3.UP * 1.1 if dog_walking else _flock_center()

	# câmera
	var k := 1.0 if _t == 0.0 else minf(6.0 * delta, 1.0)
	if _t < SHOT_GALLERY:
		# atrás e abaixo dela na escada, olhando para cima
		var cam_s := clampf(s - 3.3, 0.0, _stairs_len - 0.8)
		var cp: Array = _along(_claire_path, _claire_s, cam_s)
		var local: Vector3 = _lh.to_local(cp[0])
		var r := Vector2(local.x, local.z).length()
		local.x *= 1.95 / r
		local.z *= 1.95 / r
		_place_cam(_lh.to_global(local) + Vector3.UP * 1.3, _player.global_position + Vector3.UP * 1.0, k)
	elif _t < SHOT_SEA:
		# na varanda, olhando a porta da lanterna: ela sai, o Cebola vem atrás e senta
		_place_cam(_lw(52.0, 4.6, LH.TOP_Y + 1.45), _lw(97.0, 3.75, LH.TOP_Y + 0.8), 1.0 if _t - delta < SHOT_GALLERY else k)
	elif _t < SHOT_BLEND:
		# por cima do ombro direito dela, na altura da cabeça: o bando rondando no mar
		var from: Vector3 = _lh.to_global(Vector3(-0.6, LH.TOP_Y + 1.3, 3.3)) + sea_dir() * (_t - SHOT_SEA) * 0.08
		var look := _flock_center()
		look.y = minf(look.y, from.y + from.distance_to(look) * 0.2)
		_place_cam(from, look, 1.0 if _t - delta < SHOT_SEA else minf(1.5 * delta, 1.0))
	else:
		_blend_to_game(delta)

	# letreiros
	if _crossed(delta, SHOT_SEA + 0.6):
		_hud.title("Albatrozes à vista!", 3.6)
		_voice(_call, _flock_center(), 2.0, 0.95)
	if _crossed(delta, SHOT_SEA + 1.6):
		_hud.subtitle("Eles querem fazer ninho no farol. Espante os albatrozes com o estilingue!", 4.6)
	if _t >= CUT_END:
		_begin_playing()


func _crossed(delta: float, at: float) -> bool:
	return _t >= at and _t - delta < at


func _place_cam(from: Vector3, look: Vector3, k: float) -> void:
	_cam_look = _cam_look.lerp(look, k)
	_cam.global_position = _cam.global_position.lerp(from, k)
	if _cam.global_position.distance_to(_cam_look) > 0.01:
		_cam.look_at(_cam_look, Vector3.UP)


func _flock_center() -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for b in _birds:
		if not b.is_scared():
			sum += b.pos
			n += 1
	if n == 0:
		return claire_spot() + sea_dir() * 40.0 + Vector3.UP * 6.0
	return sum / n


## Última parte da cena: a Claire pega o estilingue e a câmera desliza da cena
## para a câmera do jogo (por cima do ombro dela).
func _blend_to_game(delta: float) -> void:
	var game_cam: Camera3D = _player.camera_rig.camera
	if _t - delta < SHOT_BLEND:
		_enter_aim()
		_blend_from = _cam.global_transform
		_blend_fov = _cam.fov
	_hold_slingshot(delta)
	var u := smoothstep(SHOT_BLEND, CUT_END - 0.1, _t)
	var to := game_cam.global_transform
	_cam.global_transform = Transform3D(_blend_from.basis.slerp(to.basis, u), _blend_from.origin.lerp(to.origin, u))
	_cam.fov = lerpf(_blend_fov, game_cam.fov, u)


## Ela levanta o estilingue e acompanha a mira (a inclinação da câmera).
func _hold_slingshot(delta: float) -> void:
	_player.model.aim = move_toward(_player.model.aim, 1.0, delta * 3.0)
	_player.model.aim_pitch = _player.camera_rig.arm.rotation.x
	_update_slingshot()


## A Claire na varanda, de frente para o mar, com o estilingue; câmera por cima do ombro.
func _enter_aim() -> void:
	_player.global_position = claire_spot()
	_player.scripted = false
	_player.aiming = true
	_player.model.rotation.y = _sea_yaw()
	_player.camera_rig.set_aim(true, _sea_yaw(), deg_to_rad(80.0))
	_slingshot.visible = true


func skip_cutscene() -> void:
	if state != CUTSCENE:
		return
	_cebola.global_position = cebola_spot()
	_cebola.model.rotation.y = _sea_yaw() + 0.35
	_cebola.scripted_speed = 0.0
	_cebola.scripted_sit = true
	for b in _birds:
		if b.mode == Albatross.ARRIVE:
			b.pos = b.slot + (b.pos - b.slot).normalized() * (b.orbit_r + 4.0)
	_hud.title("", 0.0)
	_hud.subtitle("", 0.0)
	_begin_playing()


func _begin_playing() -> void:
	if not _player.aiming:
		_enter_aim()
	_player.camera_rig.camera.make_current()
	_hud.cinematic(false)
	_hud.show_aim(true)
	world.hud.visible = true
	_cebola.scripted_sit = true
	state = PLAYING
	_t = 0.0
	world.hud.show_big("Onda 1", 2.5)
	if mode().warn:
		# no fácil o primeiro mergulho espera a explicação
		_attack_timer = 6.0
		world.hud.show_message("Mira dourada: atire! · clique ou Espaço · botão direito aproxima", 6.5)
	else:
		_attack_timer = 2.5
		world.hud.show_message("Mire com o mouse · clique ou Espaço atira · botão direito aproxima", 6.0)


func _input(event: InputEvent) -> void:
	if state != CUTSCENE or world.console.is_open:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		skip_cutscene()


func _unhandled_input(event: InputEvent) -> void:
	if state != PLAYING and state != BETWEEN and state != FAILED:
		return
	if _player.controls_locked or world.console.is_open:
		return
	# o clique que recaptura o mouse (depois do menu) não atira
	if _player.camera_rig._capture and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	var fire: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	fire = fire or (event.is_action_pressed("jump") and not event.is_echo())
	if fire:
		shoot()


# --- mini-jogo ---

func _play(delta: float) -> void:
	_t += delta
	_reload = maxf(0.0, _reload - delta)
	var drawn: bool = _reload < mode().reload * 0.6
	_pull = move_toward(_pull, 1.0 if drawn else 0.0, delta * (2.2 if drawn else 14.0))
	# a Claire fica no lugar dela, virada para onde a câmera olha
	_player.global_position = claire_spot()
	_hold_slingshot(delta)
	_cebola.global_position = cebola_spot()
	_watch_dog(delta)
	var ray := _aim_ray()
	_hud.highlight = _aim_target(ray[0], ray[1]) != null
	var marks: Array[Vector3] = []
	if mode().warn and state == PLAYING:
		for b in _birds:
			if b.mode == Albatross.ATTACK:
				marks.append(b.pos)
	_hud.targets = marks

	match state:
		PLAYING:
			_attacks(delta)
			if _wave_over():
				_wave_cleared()
		BETWEEN:
			if _crossed(delta, 2.0):
				_spawn_wave(wave, 120.0)
			if _crossed(delta, 3.0):
				world.hud.show_big("Onda %d" % (wave + 1), 2.5)
			if _t >= 5.0:
				state = PLAYING
				_t = 0.0
				_attack_timer = 2.0
		FAILED:
			if _t >= 4.5:
				nest = 0
				_clear_nest()
				_spawn_wave(wave, 110.0)
				world.hud.show_big("Onda %d" % (wave + 1), 2.5)
				state = PLAYING
				_t = 0.0
				_attack_timer = 3.0
	_update_status()


func _attacks(delta: float) -> void:
	var w: Dictionary = WAVES[wave]
	var attacking := 0
	for b in _birds:
		if b.mode == Albatross.ATTACK:
			attacking += 1
	_attack_timer -= delta
	if _attack_timer <= 0.0 and attacking < w.attackers:
		var pick: Node3D = null
		var options := []
		for b in _birds:
			var patience := 1.5
			if b == _boss:
				patience = BOSS_FURY_PATIENCE if _boss_furious else BOSS_PATIENCE
			if b.mode == Albatross.HOLD and b.mode_time > patience:
				options.append(b)
		if not options.is_empty():
			pick = options[randi() % options.size()]
			_send_attack(pick)
		_attack_timer = randf_range(w.gap[0], w.gap[1])
	# o Albatroz Mestre só vem quando os outros já foram embora
	if _boss_pending and _to_spawn == 0 and _active_count() == 0:
		_boss_pending = false
		_spawn_boss()


func _send_attack(b: Node3D) -> void:
	b.target = nest_point() + Vector3(randf_range(-0.4, 0.4), randf_range(0.3, 0.9), randf_range(-0.4, 0.4))
	b.carry(true)
	b.set_mode(Albatross.ATTACK)
	if randf() < 0.6:
		_bird_call(b, 0.0)
	if mode().warn and _bark_t <= 0.0:
		# o Cebola levanta, olha para ele e late
		_bark_t = 1.4
		_bark_bird = b
		_bark.pitch_scale = randf_range(0.95, 1.08)
		_bark.play()
		if not _told_bark:
			_told_bark = true
			world.hud.show_message("Au au! O Cebola avisa: acerte o albatroz que está brilhando!", 5.5)


## O Cebola sentado olhando os albatrozes (o que mergulha, se tiver um); depois
## de latir fica uns instantes em pé, olhando o que ele avisou.
func _watch_dog(delta: float) -> void:
	_bark_t = maxf(0.0, _bark_t - delta)
	var look: Node3D = null
	if _bark_t > 0.0 and is_instance_valid(_bark_bird) and _bark_bird.mode == Albatross.ATTACK:
		look = _bark_bird
	else:
		var bd := INF
		for b in _birds:
			if b.mode == Albatross.ATTACK and b.pos.distance_to(_cebola.global_position) < bd:
				bd = b.pos.distance_to(_cebola.global_position)
				look = b
		if look == null:
			look = _nearest_bird(_cebola.global_position)
	_cebola.scripted_sit = _bark_t <= 0.0
	_cebola.scripted_look = look.pos if look else _flock_center()


func _active_count() -> int:
	var n := 0
	for b in _birds:
		if not b.is_scared():
			n += 1
	return n


func _wave_over() -> bool:
	return _to_spawn == 0 and not _boss_pending and _active_count() == 0


func _wave_cleared() -> void:
	if wave >= WAVES.size() - 1:
		_complete()
		return
	world.hud.show_big("Onda %d concluída!" % (wave + 1), 2.6)
	wave += 1
	nest = 0
	_clear_nest()
	state = BETWEEN
	_t = 0.0


func _complete() -> void:
	state = DONE
	_t = 0.0
	_release = 3.0
	_hud.show_aim(false)
	world.hud.show_big("Missão cumprida!", 6.0)
	var pct := 0 if shots == 0 else int(round(100.0 * hits / shots))
	world.hud.show_message("Os albatrozes foram embora. Pedradas: %d · acertos: %d (%d%%)" % [shots, hits, pct], 9.0)


func _fail() -> void:
	state = FAILED
	_t = 0.0
	world.hud.show_big("O ninho ficou pronto!", 3.5)
	world.hud.show_message("Os albatrozes tomaram o farol... A Claire desmancha o ninho: vamos de novo a onda %d!" % (wave + 1), 4.5)
	for b in _birds:
		if not b.is_scared():
			b.scare()


## Devolve a Claire ao jogo normal (fim da missão ou cancelada pelo console).
func _free_claire() -> void:
	_player.aiming = false
	_player.scripted = false
	_player.camera_rig.set_aim(false)
	_player.camera_rig.camera.make_current()
	_slingshot.visible = false
	_cebola.scripted = false
	_cebola.scripted_sit = false
	_hud.show_aim(false)
	_hud.cinematic(false)
	world.hud.visible = true
	world.hud.hide_hint = false


func _update_status() -> void:
	var left := _to_spawn + _active_count() + (1 if _boss_pending else 0)
	var hard := "" if mode().warn else " (difícil)"
	_hud.set_status("Onda %d de %d%s" % [wave + 1, WAVES.size(), hard], "Albatrozes: %d" % left, "Ninho: %d de %d gravetos" % [nest, nest_max()])


# --- albatrozes ---

## Solta a onda w: os albatrozes chegam do mar, `far` metros longe, em V.
func _spawn_wave(w: int, far: float) -> void:
	var spec: Dictionary = WAVES[w]
	var m := mode()
	_to_spawn = 0
	_boss_pending = spec.boss
	var n: int = spec.count
	var sea := sea_dir()
	var side := sea.cross(Vector3.UP).normalized()
	var base := claire_spot()
	for i in n:
		var b := Albatross.new()
		b.meshes = _bird_meshes
		var row := (i + 1) / 2
		var lr := 0.0 if i == 0 else (1.0 if i % 2 == 1 else -1.0)
		b.pos = base + sea * (far + row * 6.0) + side * lr * row * 5.0 + Vector3.UP * (10.0 + randf_range(-1.5, 1.5))
		# lugar de cada um: espalhados na frente do farol, até 65° para cada lado
		var ang := deg_to_rad(lerpf(-65.0, 65.0, (i + 0.5) / n) + randf_range(-6.0, 6.0))
		var dir := sea.rotated(Vector3.UP, ang)
		b.slot = base + dir * randf_range(m.dist[0], m.dist[1]) + Vector3.UP * randf_range(m.height[0], m.height[1])
		b.orbit_r = randf_range(m.orbit[0], m.orbit[1])
		b.orbit_dir = 1.0 if randf() < 0.5 else -1.0
		b.speed = spec.speed * m.speed
		b.arrive_speed = spec.speed
		b.weave = spec.weave * m.weave
		b.hit_base = m.hit_radius
		b.vel = -sea * 11.0
		add_child(b)
		_birds.append(b)


func _spawn_boss() -> void:
	var b := Albatross.new()
	b.meshes = _bird_meshes
	b.size_mult = BOSS_SIZE
	b.hit_size = BOSS_HIT_SIZE
	b.hp = BOSS_HP
	b.pos = claire_spot() + sea_dir() * 110.0 + Vector3.UP * 14.0
	var m := mode()
	b.slot = claire_spot() + sea_dir() * m.boss_dist + Vector3.UP * 7.0
	b.orbit_r = m.boss_orbit
	b.speed = (WAVES[wave].speed + 2.5) * m.speed
	b.arrive_speed = BOSS_ARRIVE_SPEED
	b.arrive_brake = BOSS_ARRIVE_BRAKE
	b.weave = 6.5 * m.weave
	b.hit_base = m.hit_radius
	b.vel = -sea_dir() * BOSS_ARRIVE_SPEED
	add_child(b)
	_birds.append(b)
	_boss = b
	_boss_furious = false
	world.hud.show_big("O %s!" % BOSS_NAME, 3.5)
	world.hud.show_message("O chefe dos albatrozes! Ele só desiste com %d pedradas!" % BOSS_HP, 4.5)
	_boss_sounds()
	_master_arrival.play()


## Os sons do Albatroz Mestre (feitos na thread do _build_effects), prontos.
func _boss_sounds() -> void:
	if _boss_task < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_boss_task)
	_boss_task = -1
	_master_arrival.stream = _boss_arrival_wav
	var roars := AudioStreamRandomizer.new()
	for w in _boss_roar_wavs:
		roars.add_stream(-1, w)
	_master_roar = roars


func _exit_tree() -> void:
	if _boss_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_boss_task)
		_boss_task = -1


## Um albatroz chamando: o comum com a voz dele, o Albatroz Mestre rugindo bem
## mais alto.
func _bird_call(b: Node3D, db: float) -> void:
	if b == _boss and _master_roar:
		_voice(_master_roar, b.pos, db + 5.0)
	else:
		_voice(_call, b.pos, db)


func _update_birds(delta: float) -> void:
	if _birds.is_empty():
		return
	var home := lantern_point()
	_call_timer -= delta
	for i in range(_birds.size() - 1, -1, -1):
		var b: Node3D = _birds[i]
		var away: Vector3 = (b.pos - home)
		away.y = 0.0
		away = (away.normalized() + sea_dir()).normalized()
		b.update(delta, home, away)
		b.set_glow(_glow_mat if mode().warn and b.mode == Albatross.ATTACK else null)
		if b.mode == Albatross.ATTACK and b.pos.distance_to(b.target) < 2.0:
			_twig_delivered(b)
		if b.gone:
			_birds.remove_at(i)
			b.queue_free()
	if _call_timer <= 0.0 and not _birds.is_empty():
		_call_timer = randf_range(2.5, 6.0)
		var b: Node3D = _birds[randi() % _birds.size()]
		_bird_call(b, -2.0)


func _twig_delivered(b: Node3D) -> void:
	b.carry(false)
	# no fácil ele volta para o bando e depois traz outro graveto: só a pedrada
	# espanta de vez (com 8 gravetos e 5 albatrozes, senão a onda acabava sozinha)
	b.come_back = state == PLAYING and mode().warn
	b.set_mode(Albatross.FLEE)
	if state != PLAYING:
		return
	nest += 1
	_grow_nest(nest)
	if nest >= nest_max():
		_fail()
	else:
		world.hud.show_message("Um albatroz deixou um graveto no ninho! (%d de %d)" % [nest, nest_max()], 3.0)


func _nearest_bird(p: Vector3) -> Node3D:
	var best: Node3D = null
	var bd := INF
	for b in _birds:
		if b.is_scared():
			continue
		var d: float = b.pos.distance_to(p)
		if d < bd:
			bd = d
			best = b
	return best


## Origem e direção da mira (o meio da tela, na câmera do jogo).
func _aim_ray() -> Array:
	var cam: Camera3D = _player.camera_rig.camera
	var center := get_viewport().get_visible_rect().size * 0.5
	return [cam.project_ray_origin(center), cam.project_ray_normal(center)]


## Os olhos da Claire na varanda (para o raio de acerto, que cresce com a distância).
func _eye() -> Vector3:
	return claire_spot() + Vector3.UP * 1.4


## O albatroz da mira (a mira fica dourada e, no fácil, a pedra vai até ele): o
## que está na linha da mira ou, no fácil, o que passa a até assist_r metros dela
## e está a até assist_max metros (longe, a mira tem que estar mais certa, porque
## o raio é em metros); o mais perto da linha, com preferência para o que está
## mergulhando no ninho.
func _aim_target(o: Vector3, d: Vector3) -> Node3D:
	var assist_r: float = mode().assist_r
	var assist_max: float = mode().assist_max
	var eye := _eye()
	var best: Node3D = null
	var best_a := INF
	for b in _birds:
		if b.is_scared() or b.mode == Albatross.HIT:
			continue
		var to: Vector3 = b.pos - o
		var along := to.dot(d)
		if along < 0.0:
			continue
		var off := (to - d * along).length()
		var ang := atan2(off, along)
		var helped: bool = off < assist_r and to.length() < assist_max
		if off >= b.reach(eye) and not helped:
			continue
		if b.mode == Albatross.ATTACK:
			ang *= 0.6
		if ang < best_a:
			best_a = ang
			best = b
	return best


func _clear_birds() -> void:
	for b in _birds:
		b.queue_free()
	_birds.clear()
	for s in _stones:
		s.node.queue_free()
	_stones.clear()
	_to_spawn = 0
	_boss_pending = false


# --- pedras ---

func shoot() -> void:
	if _reload > 0.0:
		return
	var ray := _aim_ray()
	var o: Vector3 = ray[0]
	var d: Vector3 = ray[1]
	var aim := o + d * 60.0
	var from := _pouch.global_position
	var speed: float = mode().stone_speed
	# no fácil a pedra vai buscar o albatroz da mira: sai apontada para onde ele
	# vai estar quando ela chegar e vai virando atrás dele
	var target: Node3D = _aim_target(o, d) if mode().assist_r > 0.0 else null
	if target:
		aim = target.pos + target.vel * (from.distance_to(target.pos) / speed)
	var node := MeshInstance3D.new()
	node.mesh = _stone_mesh
	add_child(node)
	var streak := MeshInstance3D.new()
	streak.mesh = _streak_mesh
	streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(streak)
	node.global_position = from
	_stones.append({"node": node, "streak": streak, "pos": from, "vel": (aim - from).normalized() * speed,
		"age": 0.0, "flown": 0.0, "target": target})
	shots += 1
	_reload = mode().reload
	_pull = 0.0
	_snap.play()


func _update_stones(delta: float) -> void:
	if _stones.is_empty():
		return
	var space := get_world_3d().direct_space_state
	var eye := _eye()
	for i in range(_stones.size() - 1, -1, -1):
		var s: Dictionary = _stones[i]
		var p0: Vector3 = s.pos
		var tb = s.target
		# passou do alcance do estilingue: perde a força e cai no mar, sem acertar
		var spent: bool = s.flown > mode().range
		if spent:
			s.target = null
			s.vel = s.vel * exp(-6.0 * delta) + Vector3.DOWN * 14.0 * delta
		elif is_instance_valid(tb) and not tb.is_scared() and tb.mode != Albatross.HIT:
			var v: Vector3 = s.vel
			var want: Vector3 = tb.pos - p0
			s.vel = v.normalized().slerp(want.normalized(), minf(mode().homing * delta, 1.0)) * v.length()
		else:
			s.target = null
			s.vel += Vector3.DOWN * mode().gravity * delta
		var p1: Vector3 = p0 + s.vel * delta
		s.age += delta
		s.flown += p0.distance_to(p1)
		var done: bool = s.age > 3.0 or p1.y < world.water_level()
		# acertou um albatroz?
		for b in _birds:
			if spent or b.is_scared() or b.mode == Albatross.HIT:
				continue
			if _seg_dist(b.pos, p0, p1) < b.reach(eye):
				_hit_bird(b, (s.vel as Vector3).normalized())
				done = true
				break
		if not done:
			var q := PhysicsRayQueryParameters3D.create(p0, p1, STONE_MASK, [_player.get_rid()])
			done = not space.intersect_ray(q).is_empty()
		s.pos = p1
		_place_stone(s)
		if done:
			s.node.queue_free()
			_stones.remove_at(i)


## A pedra no lugar dela, virada para onde vai, com o rastro atrás (que cresce
## até STREAK conforme ela se afasta do estilingue).
func _place_stone(s: Dictionary) -> void:
	var dir: Vector3 = (s.vel as Vector3).normalized()
	var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.FORWARD
	(s.node as Node3D).global_transform = Transform3D(Basis.looking_at(dir, up), s.pos)
	var len := minf(STREAK, s.flown * 0.8)
	var streak: MeshInstance3D = s.streak
	streak.visible = len > 0.05
	streak.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1.0, maxf(len, 0.01), 1.0)), Vector3(0.0, 0.0, len * 0.5))


func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.000001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _hit_bird(b: Node3D, dir: Vector3) -> void:
	hits += 1
	var scared: bool = b.hit(dir)
	# penas menores quando o acerto é perto da câmera (senão tampam a tela)
	var near := clampf(b.pos.distance_to(_player.camera_rig.camera.global_position) / 14.0, 0.3, 1.0)
	_feathers.scale_amount_min = 0.6 * near
	_feathers.scale_amount_max = 1.3 * near
	_feathers.global_position = b.pos
	_feathers.restart()
	_thud.play()
	_hud.hit_marker()
	if b != _boss:
		_voice(_squawk, b.pos, 4.0)
		return
	# o Albatroz Mestre grita mais grave e mais alto
	_voice(_squawk, b.pos, 6.0, 0.72)
	if scared:
		world.hud.show_message("O %s desistiu!" % BOSS_NAME, 3.0)
		return
	var left := "Falta 1 pedrada." if b.hp == 1 else "Faltam %d pedradas." % b.hp
	if b.hp <= BOSS_FURY_HP and not _boss_furious:
		# furioso: mais rápido, ziguezagueando mais e mergulhando com menos espera
		_boss_furious = true
		b.speed *= BOSS_FURY
		b.weave *= BOSS_FURY
		world.hud.show_big("O %s ficou furioso!" % BOSS_NAME, 2.8)
		world.hud.show_message("Cuidado, agora ele está mais rápido! " + left, 3.5)
		if _master_roar:
			_voice(_master_roar, b.pos, 4.0)
	else:
		world.hud.show_message("Acertou o %s! %s" % [BOSS_NAME, left], 2.5)


# --- console ---

func state_name() -> String:
	return STATE_NAMES[state]


## Pula para a onda n (0, 1 ou 2), já jogando (a cena é pulada).
func jump_to_wave(n: int) -> void:
	if state == AVAILABLE or state == DONE:
		start()
	skip_cutscene()
	_clear_birds()
	wave = clampi(n, 0, WAVES.size() - 1)
	nest = 0
	_clear_nest()
	_spawn_wave(wave, 70.0)
	world.hud.show_big("Onda %d" % (wave + 1), 2.5)
	state = PLAYING
	_t = 0.0
	_attack_timer = 3.0


## Termina a onda atual na hora (todos fogem).
func finish_wave() -> void:
	if state != PLAYING:
		return
	_to_spawn = 0
	_boss_pending = false
	for b in _birds:
		if not b.is_scared():
			b.scare()


## Troca o modo ("facil" ou "dificil"); no meio do jogo, a onda atual recomeça
## do zero com as regras novas.
func set_difficulty(key: String) -> void:
	difficulty = key
	if state in [PLAYING, BETWEEN, FAILED]:
		jump_to_wave(wave)


## Cancela a missão: tudo volta como antes e ela fica disponível de novo.
func cancel() -> void:
	_clear_birds()
	_clear_nest()
	state = AVAILABLE
	wave = 0
	nest = 0
	_player.model.aim = 0.0
	_armed = false
	_free_claire()


func status_lines() -> Array:
	var out := ["Missão \"%s\": %s · modo %s" % [TITLE, state_name(), mode().name]]
	if state in [PLAYING, BETWEEN, FAILED]:
		out.append("Onda %d de %d · ninho %d de %d · pedradas %d · acertos %d" % [wave + 1, WAVES.size(), nest, nest_max(), shots, hits])
	var counts := {}
	for b in _birds:
		var k: String = "voltando para o bando" if b.come_back else ["chegando", "rondando", "mergulhando", "atingido", "fugindo"][b.mode]
		counts[k] = counts.get(k, 0) + 1
	if not counts.is_empty():
		var parts := []
		for k in counts:
			parts.append("%d %s" % [counts[k], k])
		out.append("Albatrozes: " + ", ".join(parts))
	if is_instance_valid(_boss) and not _boss.is_scared():
		out.append("%s: aguenta mais %d pedrada(s)%s" % [BOSS_NAME, _boss.hp, " · furioso" if _boss_furious else ""])
	elif _boss_pending:
		out.append("%s: vem depois dos outros desta onda" % BOSS_NAME)
	return out
