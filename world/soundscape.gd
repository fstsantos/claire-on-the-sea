extends Node
## As músicas e a mixagem: o tema da abertura e a música de pirata de dentro do
## farol (as duas compostas por código numa thread, para não travar o jogo), o
## canto da sereia, o eco de sala de pedra do farol e o limitador no Master.
## (O barulho do mar fica em sea.gd, o "plim" das conchas em shell_hunt.gd.)

const AudioGen := preload("res://world/audio_gen.gd")

const LIGHTHOUSE_BUS := &"Farol"
const LIGHTHOUSE_MUSIC_DB := -13.0

## O farol (lighthouse.gd), para saber quando quem ouve está lá dentro.
var lighthouse: Node3D
## Quem ouve (a Claire).
var listener: Node3D

var _opening_task := -1
var _opening_theme: AudioStream
var _lighthouse_task := -1
var _lighthouse_theme: AudioStream
var _lighthouse_music: AudioStreamPlayer
var _lighthouse_mix := 0.0
var _song: AudioStreamPlayer


## Começa a compor o tema da abertura numa thread (enquanto a ilha é montada).
func start_opening_theme() -> void:
	_opening_task = WorkerThreadPool.add_task(func() -> void: _opening_theme = AudioGen.opening_theme())


## O tema da abertura (espera a thread terminar, se ainda não terminou).
func opening_theme() -> AudioStream:
	if _opening_task != -1:
		WorkerThreadPool.wait_for_task_completion(_opening_task)
		_opening_task = -1
	return _opening_theme


func build() -> void:
	_master_limiter()
	_song = AudioStreamPlayer.new()
	_song.stream = AudioGen.mermaid_song()
	_song.volume_db = -2.0
	add_child(_song)
	_lighthouse_music = AudioStreamPlayer.new()
	_lighthouse_music.bus = _lighthouse_bus()
	add_child(_lighthouse_music)


## Começa a compor a música do farol numa thread, com o jogo já rodando; ela só
## entra quando ficar pronta.
func start_lighthouse_theme() -> void:
	_lighthouse_task = WorkerThreadPool.add_task(func() -> void: _lighthouse_theme = AudioGen.pirate_theme())


func play_mermaid_song() -> void:
	_song.play()


## Limitador no fim de tudo (barramento Master): quando vários sons fortes
## coincidem (um albatroz gritando perto, o rugido do Albatroz Mestre, a chegada
## dele), o volume encosta no teto em vez de estourar. Só age nesses picos.
static func _master_limiter() -> void:
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter:
			return
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, lim)


## Barramento da música do farol, com um eco curto de sala de pedra (criado uma
## vez só; o /reiniciar recarrega a cena, mas o AudioServer continua o mesmo).
static func _lighthouse_bus() -> StringName:
	if AudioServer.get_bus_index(LIGHTHOUSE_BUS) == -1:
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, LIGHTHOUSE_BUS)
		AudioServer.set_bus_send(idx, &"Master")
		var reverb := AudioEffectReverb.new()
		reverb.room_size = 0.5
		reverb.damping = 0.55
		reverb.spread = 0.8
		reverb.hipass = 0.15
		reverb.dry = 0.92
		reverb.wet = 0.2
		AudioServer.add_bus_effect(idx, reverb)
	return LIGHTHOUSE_BUS


func _process(delta: float) -> void:
	_update_lighthouse_music(delta)


## Música de pirata quando quem ouve está dentro do farol: entra devagar quando
## passa da porta e some devagar quando sai (e recomeça do início na próxima vez).
func _update_lighthouse_music(delta: float) -> void:
	if _lighthouse_music == null:
		return
	if _lighthouse_task != -1:
		if not WorkerThreadPool.is_task_completed(_lighthouse_task):
			return
		WorkerThreadPool.wait_for_task_completion(_lighthouse_task)
		_lighthouse_task = -1
		_lighthouse_music.stream = _lighthouse_theme
	var inside: bool = listener != null and lighthouse != null and lighthouse.inside(listener.global_position)
	_lighthouse_mix = move_toward(_lighthouse_mix, 1.0 if inside else 0.0, delta / (1.5 if inside else 2.5))
	if _lighthouse_mix <= 0.0:
		if _lighthouse_music.playing:
			_lighthouse_music.stop()
		return
	if not _lighthouse_music.playing:
		_lighthouse_music.play()
	var g := _lighthouse_mix * _lighthouse_mix * (3.0 - 2.0 * _lighthouse_mix)
	_lighthouse_music.volume_db = LIGHTHOUSE_MUSIC_DB + linear_to_db(maxf(g, 0.0001))


func _exit_tree() -> void:
	# não deixa as threads das músicas escrevendo num mundo que já foi embora
	for task in [_opening_task, _lighthouse_task]:
		if task != -1:
			WorkerThreadPool.wait_for_task_completion(task)
	_opening_task = -1
	_lighthouse_task = -1
