extends CanvasLayer
## Abertura: a tela clareia a partir do preto, a música começa e a frase
## "Uma nova aventura começa aqui..." aparece no meio da tela (os três pontinhos
## surgem um de cada vez), fica um pouco e some. Avisa com `finished`; a música
## continua tocando por mais alguns segundos e o player dela se apaga ao terminar.

signal finished

const TEXT := "Uma nova aventura começa aqui..."
## Tempos, em segundos desde o começo.
const BLACK_OUT := 3.2
const TEXT_IN := 1.6
const TEXT_FADE := 2.2
const DOTS_AT := 3.9
const DOT_GAP := 0.5
const TEXT_OUT := 9.6
const TEXT_GONE := 12.0
const BUS := &"Abertura"
## Altura da frase na tela (0 = topo, 1 = pé): um pouco acima do meio, porque a
## cabeça da Claire fica bem no centro (a câmera gira em volta dela).
const TEXT_Y := 0.44

## Música gerada por AudioGen.opening_theme().
var music: AudioStream

var _black: ColorRect
var _shade: TextureRect
var _label: Label
var _player: AudioStreamPlayer
var _t := 0.0
var _frames := 0
var _done := false


func _ready() -> void:
	layer = 8  # acima da HUD, abaixo do menu de pausa e do console

	# faixa escura e difusa atrás da frase, para ela não sumir no céu claro do amanhecer
	var grad := Gradient.new()
	grad.set_color(0, Color(0.03, 0.02, 0.06, 0.5))
	grad.set_color(1, Color(0.03, 0.02, 0.06, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 256
	tex.height = 64
	_shade = TextureRect.new()
	_shade.texture = tex
	_shade.stretch_mode = TextureRect.STRETCH_SCALE
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.anchor_left = 0.1
	_shade.anchor_right = 0.9
	_shade.anchor_top = TEXT_Y
	_shade.anchor_bottom = TEXT_Y
	_shade.offset_top = -120
	_shade.offset_bottom = 120
	_shade.modulate.a = 0.0
	add_child(_shade)

	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Book Antiqua", "Constantia", "DejaVu Serif", "Liberation Serif", "serif"])
	font.font_italic = true
	var ls := LabelSettings.new()
	ls.font = font
	ls.font_size = 66
	ls.font_color = Color(1.0, 0.95, 0.84)
	ls.outline_size = 3
	ls.outline_color = Color(0.12, 0.05, 0.1, 0.55)
	ls.shadow_size = 14
	ls.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	ls.shadow_offset = Vector2(0, 3)
	_label = Label.new()
	_label.label_settings = ls
	_label.text = TEXT
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# esconde os pontinhos sem mexer no centro da frase
	_label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_label.visible_characters = TEXT.length() - 3
	_label.anchor_left = 0.0
	_label.anchor_right = 1.0
	_label.anchor_top = TEXT_Y
	_label.anchor_bottom = TEXT_Y
	_label.offset_top = -60
	_label.offset_bottom = 60
	_label.modulate.a = 0.0
	add_child(_label)

	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black)

	if music:
		_player = AudioStreamPlayer.new()
		_player.stream = music
		_player.volume_db = -3.0
		_player.bus = _music_bus()
		_player.finished.connect(_player.queue_free)
		add_child(_player)


## Barramento com coro e eco grande para a música (criado uma vez só; o /reiniciar
## recarrega a cena, mas o AudioServer continua o mesmo).
static func _music_bus() -> StringName:
	if AudioServer.get_bus_index(BUS) == -1:
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, BUS)
		AudioServer.set_bus_send(idx, &"Master")
		var chorus := AudioEffectChorus.new()
		chorus.voice_count = 2
		chorus.dry = 1.0
		chorus.wet = 0.3
		AudioServer.add_bus_effect(idx, chorus)
		var reverb := AudioEffectReverb.new()
		reverb.room_size = 0.85
		reverb.damping = 0.35
		reverb.spread = 1.0
		reverb.hipass = 0.08
		reverb.dry = 0.85
		reverb.wet = 0.42
		AudioServer.add_bus_effect(idx, reverb)
	return BUS


func _process(delta: float) -> void:
	# Os primeiros quadros demoram (shaders compilando): a tela fica preta e a
	# música só começa quando a imagem já está andando.
	_frames += 1
	if _frames < 4:
		return
	if _t == 0.0 and _player:
		_player.play()
	_t += minf(delta, 0.1)
	_black.modulate.a = 1.0 - smoothstep(0.0, BLACK_OUT, _t)
	_black.visible = _black.modulate.a > 0.001

	var shown := smoothstep(TEXT_IN, TEXT_IN + TEXT_FADE, _t) * (1.0 - smoothstep(TEXT_OUT, TEXT_GONE, _t))
	_label.modulate.a = shown
	_shade.modulate.a = shown
	# sobe de leve ao aparecer e continua flutuando devagar
	var rise := (1.0 - smoothstep(TEXT_IN, TEXT_IN + TEXT_FADE + 0.6, _t)) * 14.0 - (_t - TEXT_IN) * 0.9
	_label.offset_top = -60.0 + rise
	_label.offset_bottom = 60.0 + rise
	var dots := clampi(floori((_t - DOTS_AT) / DOT_GAP) + 1, 0, 3)
	_label.visible_characters = TEXT.length() - 3 + dots

	if _t >= TEXT_GONE and not _done:
		_done = true
		finished.emit()
		_label.queue_free()
		_shade.queue_free()
		_black.queue_free()
		set_process(false)
