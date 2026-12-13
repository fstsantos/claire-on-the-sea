extends CanvasLayer
## Tela da missão do farol (mission_albatross.gd): na cena, as faixas pretas de
## cinema, o "Esc pular" e os letreiros; no mini-jogo, a mira no meio da tela
## (fica dourada com um albatroz na linha e pisca um X quando a pedra acerta), o
## quadro da onda no canto de cima à direita, embaixo do relógio, e, no modo
## fácil, um anel dourado em volta do albatroz que vai mergulhar no ninho (ou uma
## seta na borda da tela, apontando para ele, se ele estiver fora dela).

const TextStyle := preload("res://ui/text_style.gd")
const GOLD := Color(1.0, 0.82, 0.3)

## Mira apontando para um albatroz (a mira fica dourada).
var highlight := false
## Onde estão os albatrozes que mergulham (no mundo), para os anéis e setas.
var targets: Array[Vector3] = []

var _bars := 0.0
var _bars_on := false
var _top: ColorRect
var _bottom: ColorRect
var _skip: Label
var _title: Label
var _subtitle: Label
var _title_time := 0.0
var _sub_time := 0.0
var _title_age := 0.0
var _cross: Control
var _marks: Control
var _pulse := 0.0
var _aim_on := false
var _hit := 0.0
var _panel: VBoxContainer
var _wave: Label
var _birds: Label
var _nest: Label


func _ready() -> void:
	layer = 12
	_top = _bar()
	_bottom = _bar()

	_skip = _label(24, 3)
	_skip.text = "Esc  pular"
	_skip.anchor_left = 1.0
	_skip.anchor_right = 1.0
	_skip.anchor_top = 1.0
	_skip.anchor_bottom = 1.0
	_skip.offset_left = -220
	_skip.offset_right = -28
	_skip.offset_top = -62
	_skip.offset_bottom = -22
	_skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip.modulate.a = 0.0

	_title = _label(72, 9)
	_title.anchor_left = 0.0
	_title.anchor_right = 1.0
	_title.anchor_top = 0.26
	_title.anchor_bottom = 0.26
	_title.offset_top = -60
	_title.offset_bottom = 60
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.modulate.a = 0.0

	_subtitle = _label(36, 5)
	_subtitle.anchor_left = 0.1
	_subtitle.anchor_right = 0.9
	_subtitle.anchor_top = 0.26
	_subtitle.anchor_bottom = 0.26
	_subtitle.offset_top = 60
	_subtitle.offset_bottom = 150
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle.modulate.a = 0.0

	_marks = Control.new()
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marks.draw.connect(_draw_marks)
	add_child(_marks)

	_cross = Control.new()
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross.set_anchors_preset(Control.PRESET_CENTER)
	_cross.draw.connect(_draw_cross)
	_cross.modulate.a = 0.0
	add_child(_cross)

	_panel = VBoxContainer.new()
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -330
	_panel.offset_right = -24
	_panel.offset_top = 64
	_panel.add_theme_constant_override("separation", -2)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.modulate.a = 0.0
	add_child(_panel)
	_wave = _label(32, 4, _panel)
	_birds = _label(28, 4, _panel)
	_nest = _label(28, 4, _panel)
	for l in [_wave, _birds, _nest]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _bar() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color.BLACK
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.anchor_right = 1.0
	add_child(r)
	return r


func _label(size: int, halo: int, parent: Node = self) -> Label:
	var l := Label.new()
	var s := LabelSettings.new()
	s.font_size = size
	l.label_settings = s
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	TextStyle.apply(l, halo)
	parent.add_child(l)
	return l


## Faixas de cinema e o "Esc pular" (na cena).
func cinematic(on: bool) -> void:
	_bars_on = on


## Letreiro grande da cena (some sozinho depois de `seconds`).
func title(text: String, seconds := 4.0) -> void:
	_title.text = text
	_title_time = seconds
	_title_age = 0.0


func subtitle(text: String, seconds := 4.0) -> void:
	_subtitle.text = text
	_sub_time = seconds


func show_aim(on: bool) -> void:
	_aim_on = on


func hit_marker() -> void:
	_hit = 1.0


func set_status(wave_text: String, birds_text: String, nest_text: String) -> void:
	_wave.text = wave_text
	_birds.text = birds_text
	_nest.text = nest_text


func _process(delta: float) -> void:
	_bars = move_toward(_bars, 1.0 if _bars_on else 0.0, delta * 1.6)
	var e := _bars * _bars * (3.0 - 2.0 * _bars)
	var h := get_viewport().get_visible_rect().size.y * 0.11 * e
	_top.offset_bottom = h
	_bottom.anchor_top = 1.0
	_bottom.anchor_bottom = 1.0
	_bottom.offset_top = -h
	_bottom.offset_bottom = 0.0
	_skip.modulate.a = move_toward(_skip.modulate.a, 0.85 if _bars_on else 0.0, delta * 2.0)

	_title_time -= delta
	_title_age += delta
	_title.modulate.a = move_toward(_title.modulate.a, 1.0 if _title_time > 0.0 else 0.0, delta * 2.0)
	_title.pivot_offset = _title.size * 0.5
	_title.scale = Vector2.ONE * (1.0 + 0.25 * exp(-_title_age * 5.0) * cos(_title_age * 14.0))
	_sub_time -= delta
	_subtitle.modulate.a = move_toward(_subtitle.modulate.a, 1.0 if _sub_time > 0.0 else 0.0, delta * 2.0)

	_cross.modulate.a = move_toward(_cross.modulate.a, 1.0 if _aim_on else 0.0, delta * 3.0)
	_panel.modulate.a = _cross.modulate.a
	_hit = maxf(0.0, _hit - delta * 2.5)
	if _cross.modulate.a > 0.0:
		_cross.queue_redraw()
	_pulse = fmod(_pulse + delta, TAU * 10.0)
	_marks.modulate.a = _cross.modulate.a
	_marks.queue_redraw()


## Anel pulsando em volta de cada albatroz que mergulha; fora da tela (ou atrás
## da câmera), uma seta na borda apontando para o lado dele.
func _draw_marks() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or targets.is_empty() or not _aim_on:
		return
	var size := _marks.size
	var mid := size * 0.5
	var dark := Color(0.05, 0.05, 0.06, 0.8)
	var beat := 0.5 + 0.5 * sin(_pulse * 7.0)
	for p in targets:
		var behind := cam.is_position_behind(p)
		var sp := cam.unproject_position(p)
		var inside := not behind and Rect2(Vector2.ZERO, size).grow(-30.0).has_point(sp)
		if inside:
			var dist := cam.global_position.distance_to(p)
			var r := clampf(900.0 / maxf(dist, 1.0), 26.0, 80.0) + 5.0 * beat
			_marks.draw_arc(sp, r, 0.0, TAU, 48, dark, 7.0, true)
			_marks.draw_arc(sp, r, 0.0, TAU, 48, Color(GOLD, 0.75 + 0.25 * beat), 3.5, true)
			continue
		# direção do albatroz na tela (atrás da câmera a projeção vem invertida)
		var dir := (sp - mid)
		if behind:
			dir = -dir
		if dir.length_squared() < 1.0:
			dir = Vector2.DOWN
		dir = dir.normalized()
		# nas bordas dos lados, numa faixa abaixo do minimapa e acima das dicas; em
		# cima ou embaixo só se ele estiver quase reto acima ou abaixo
		var edge := mid - Vector2(70.0, 70.0)
		var tip: Vector2
		if absf(dir.x) > 0.35:
			var y := clampf(dir.y / absf(dir.x) * edge.x, -size.y * 0.15, size.y * 0.25)
			tip = Vector2(mid.x + signf(dir.x) * edge.x, mid.y + y)
		else:
			tip = Vector2(mid.x + clampf(dir.x / absf(dir.y) * edge.y, -size.x * 0.3, size.x * 0.3), mid.y + signf(dir.y) * edge.y)
		tip += dir * 8.0 * beat
		var side := dir.orthogonal()
		var pts := PackedVector2Array([tip + dir * 26.0, tip - dir * 10.0 + side * 22.0, tip - dir * 10.0 - side * 22.0])
		_marks.draw_colored_polygon(pts, Color(GOLD, 0.8 + 0.2 * beat))
		pts.append(pts[0])
		_marks.draw_polyline(pts, dark, 3.0, true)


func _draw_cross() -> void:
	var col := GOLD if highlight else Color(1.0, 0.98, 0.94)
	var dark := Color(0.05, 0.05, 0.06, 0.8)
	_cross.draw_arc(Vector2.ZERO, 13.0, 0.0, TAU, 40, dark, 4.0, true)
	_cross.draw_arc(Vector2.ZERO, 13.0, 0.0, TAU, 40, col, 2.0, true)
	_cross.draw_circle(Vector2.ZERO, 3.2, dark)
	_cross.draw_circle(Vector2.ZERO, 2.0, col)
	for k in 4:
		var d := Vector2.from_angle(k * PI * 0.5)
		_cross.draw_line(d * 17.0, d * 25.0, dark, 4.0, true)
		_cross.draw_line(d * 17.0, d * 25.0, col, 2.0, true)
	if _hit > 0.0:
		var c := Color(GOLD, _hit)
		for k in 4:
			var d := Vector2.from_angle(PI * 0.25 + k * PI * 0.5)
			_cross.draw_line(d * 7.0, d * (16.0 + 6.0 * (1.0 - _hit)), c, 3.0, true)
