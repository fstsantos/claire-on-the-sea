extends CanvasLayer
## Logo do Pereira Games: o jogo começa aqui (ui/splash.tscn é a cena principal).
## A tela começa preta e a vinheta (AudioGen.logo_sting) cresce do silêncio num
## ronco grave até o "tum"; só depois desse pico o logo acende, e um brilho
## atravessa as letras. Com o logo parado na tela, a ilha (world/main.tscn) é montada por trás:
## o jogo trava um instante, mas a imagem é a mesma e o som continua. Depois o
## logo apaga para o preto e a abertura da ilha (ui/opening.gd) clareia do preto
## com a frase e a música. Com a ilha pronta, qualquer tecla ou clique pula o logo.
## O Esc pula a qualquer momento: o logo e a vinheta somem na hora, a ilha é
## montada com a tela já preta (se ainda não estava) e a abertura clareia do preto.

const AudioGen := preload("res://world/audio_gen.gd")
const LogoTexture := preload("res://ui/pereira-games-logo.jpeg")
const LogoShader := preload("res://ui/logo.gdshader")
const WORLD_SCENE := "res://world/main.tscn"
const BUS := &"Logo"
const VOLUME_DB := -2.0

## Tempos em segundos a partir do começo da vinheta.
## Preto antes de tudo: a janela abre e o som termina de ser gerado.
const BLACK_BEFORE := 0.5
## O "tum" (pico) da vinheta: até aqui a tela fica preta e o som cresce.
const IMPACT := AudioGen.LOGO_IMPACT
## Depois do pico o logo acende.
const FADE_IN := 1.6
## Com o logo aceso, o brilho atravessa as letras.
const SWEEP := 1.2
## Com o brilho já passado, a ilha é montada por trás do logo parado.
const BUILD_AT := IMPACT + FADE_IN + SWEEP + 0.2
## O logo fica na tela pelo menos até aqui (contando o tempo da montagem).
const HOLD_UNTIL := 6.8
const FADE_OUT := 1.4
## Quando o Esc pula o logo: o logo e o som somem nesse tempo e a tela fica
## preta por alguns quadros (para o preto aparecer antes de a montagem travar).
const SKIP_FADE := 0.25
const SKIP_BLACK_FRAMES := 3
## Aproximação lenta do logo, do começo ao fim.
const ZOOM := 0.05

var _black: ColorRect
var _logo: TextureRect
var _mat: ShaderMaterial
var _sound: AudioStreamPlayer
var _sting: AudioStream
var _sting_task := -1
var _world: Node
var _wait := 0.0
## Tempo do logo (-1 enquanto espera o som); o fade out começa em _out_t.
var _t := -1.0
var _out_t := -1.0
var _start_ms := 0
var _built_ms := 0
var _done := false
## Quanto o logo está aceso agora (0 a 1).
var _shown := 0.0
## O Esc pediu para pular o logo: de onde o logo e o som apagam, e há quanto tempo.
var _skip := false
var _skip_t := 0.0
var _skip_from := 0.0
var _skip_db := VOLUME_DB
var _black_frames := 0


func _ready() -> void:
	layer = 100  # acima de tudo: HUD, abertura, menu e console
	process_mode = Node.PROCESS_MODE_ALWAYS  # a ilha fica parada por trás até o logo sair
	_sting_task = WorkerThreadPool.add_task(func() -> void: _sting = AudioGen.logo_sting())

	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black)

	_mat = ShaderMaterial.new()
	_mat.shader = LogoShader
	_logo = TextureRect.new()
	_logo.texture = LogoTexture
	_logo.material = _mat
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# a imagem (fundo preto, letras em ~86% dela) ocupa 40% da largura da tela
	_logo.anchor_left = 0.3
	_logo.anchor_right = 0.7
	_logo.anchor_top = 0.3
	_logo.anchor_bottom = 0.7
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo.resized.connect(func() -> void: _logo.pivot_offset = _logo.size * 0.5)
	add_child(_logo)


func _process(delta: float) -> void:
	if _done:
		return
	var dt := minf(delta, 0.05)
	if _skip:
		_process_skip(dt)
		return
	if _t < 0.0:
		_wait += dt
		if _wait < BLACK_BEFORE or not WorkerThreadPool.is_task_completed(_sting_task):
			return
		WorkerThreadPool.wait_for_task_completion(_sting_task)
		_play_sting()
		_t = 0.0
		_start_ms = Time.get_ticks_msec()
	_t += dt

	var shown := smoothstep(IMPACT, IMPACT + FADE_IN, _t)
	var out := 0.0
	if _out_t >= 0.0:
		out = smoothstep(0.0, FADE_OUT, _t - _out_t)
		shown *= 1.0 - out
		_sound.volume_db = VOLUME_DB + linear_to_db(maxf(1.0 - out, 0.001))
	_shown = shown
	_mat.set_shader_parameter("fade", shown)
	_mat.set_shader_parameter("sweep", (_t - IMPACT - FADE_IN) / SWEEP)
	_logo.scale = Vector2.ONE * (1.0 + ZOOM * _t / (HOLD_UNTIL + FADE_OUT))

	if _world == null:
		if _t >= BUILD_AT:
			_build_world()
		return
	if _out_t < 0.0:
		var now := Time.get_ticks_msec()
		if now - _start_ms >= HOLD_UNTIL * 1000.0 and now - _built_ms >= 400:
			_out_t = _t
	elif _t - _out_t >= FADE_OUT:
		_finish()


## Esc: o logo e a vinheta somem em SKIP_FADE; com a tela já preta, a ilha
## é montada (se ainda não estava) e a abertura começa no quadro seguinte.
func _process_skip(dt: float) -> void:
	_skip_t += dt
	var k := smoothstep(0.0, SKIP_FADE, _skip_t)
	_mat.set_shader_parameter("fade", _skip_from * (1.0 - k))
	if _sound:
		_sound.volume_db = _skip_db + linear_to_db(maxf(1.0 - k, 0.001))
	if k < 1.0:
		return
	_black_frames += 1
	if _black_frames < SKIP_BLACK_FRAMES:
		return
	if _sound and _sound.playing:
		_sound.stop()
	if _world == null:
		if _t < 0.0:
			# a vinheta nem chegou a tocar; a tarefa dela ainda precisa ser esperada
			WorkerThreadPool.wait_for_task_completion(_sting_task)
			_t = 0.0
		_build_world()
		return
	_finish()


func _start_skip() -> void:
	if _skip:
		return
	_skip = true
	_skip_from = _shown
	if _sound:
		_skip_db = _sound.volume_db


func _play_sting() -> void:
	_sound = AudioStreamPlayer.new()
	_sound.stream = _sting
	_sound.volume_db = VOLUME_DB
	_sound.bus = _bus()
	add_child(_sound)
	_sound.play()


## Barramento com eco de sala grande para a vinheta (criado uma vez só).
static func _bus() -> StringName:
	if AudioServer.get_bus_index(BUS) == -1:
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, BUS)
		AudioServer.set_bus_send(idx, &"Master")
		var reverb := AudioEffectReverb.new()
		reverb.room_size = 0.9
		reverb.damping = 0.3
		reverb.spread = 1.0
		reverb.hipass = 0.05
		reverb.dry = 0.85
		reverb.wet = 0.45
		AudioServer.add_bus_effect(idx, reverb)
	return BUS


## Monta a ilha por trás do logo, parada (pausada) até o logo sair. A abertura
## dela só começa no _finish.
func _build_world() -> void:
	var start := Time.get_ticks_msec()
	get_tree().paused = true
	var scene := load(WORLD_SCENE) as PackedScene
	_world = scene.instantiate()
	_world.hold_opening = true
	get_tree().root.add_child(_world)
	# o /reiniciar recarrega a cena atual: a ilha, não o logo
	get_tree().current_scene = _world
	# o último nó recebe as teclas primeiro: assim o logo as segura antes do jogo
	get_parent().move_child(self, -1)
	_built_ms = Time.get_ticks_msec()
	print("Logo do Pereira: ilha montada em %d ms" % (_built_ms - start))


## O logo apagou (e a vinheta junto): solta a ilha e começa a abertura, que
## nasce preta; o logo sai dois quadros depois, com ela já na tela.
func _finish() -> void:
	_done = true
	get_tree().paused = false
	_world.start_opening()
	await get_tree().process_frame
	await get_tree().process_frame
	queue_free()


func _input(event: InputEvent) -> void:
	if _done:
		return
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		if not event.is_pressed() or event.is_echo():
			return
		if event is InputEventKey and (event as InputEventKey).keycode == KEY_ESCAPE:
			_start_skip()
		elif _world and _out_t < 0.0:
			_out_t = _t
