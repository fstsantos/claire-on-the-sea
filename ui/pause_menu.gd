extends CanvasLayer
## Menu de pausa (Esc): Continuar, Opções, Sobre, Sair.
## Com o menu aberto o jogo fica parado; Esc de novo volta ao jogo.
## As opções ficam salvas por settings.gd.
## Os botões são tábuas de madeira velha (ui/plank.gdshader) e um "X" de mapa do
## tesouro (ui/treasure_marker.gdshader) fica à esquerda da opção escolhida.

const Settings := preload("res://ui/settings.gd")
const Icon := preload("res://icon.png")
const PlankShader := preload("res://ui/plank.gdshader")
const MarkerShader := preload("res://ui/treasure_marker.gdshader")
const PLANK_MARGIN := 6.0
const CREAM := Color(1.0, 0.95, 0.84)

const GOLD := Color(1.0, 0.86, 0.45)
const MAGENTA := Color(0.82, 0.16, 0.52)

var world: Node3D

var _settings: Dictionary
var _menu: Control
var _main_buttons: VBoxContainer
var _options: Control
var _about: Control
var _font: SystemFont
var _planks: Array[Dictionary] = []
var _marker: ColorRect
var _marker_pos := Vector2.ZERO
var _time := 0.0


func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS  # funciona com o jogo parado
	_settings = Settings.load_values()
	Settings.apply(_settings, world.player)

	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Segoe UI Black", "Arial Black", "Arial Rounded MT Bold", "Trebuchet MS", "DejaVu Sans"])
	_font.font_weight = 900
	_build_menu()


func is_open() -> bool:
	return _menu.visible


# --- abrir e fechar ---

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if not _menu.visible:
		open()
	elif not _main_buttons.visible:
		# Esc nas telas de Opções/Sobre volta ao menu principal
		_show_page(_main_buttons)
	else:
		close()
	get_viewport().set_input_as_handled()


func open() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_page(_main_buttons)
	_menu.visible = true
	_marker.visible = false


func close() -> void:
	_menu.visible = false
	get_tree().paused = false
	if not OS.get_cmdline_user_args().has("--no-capture"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# --- visual ---

func _title_label(size: int) -> Label:
	var l := Label.new()
	var s := LabelSettings.new()
	s.font = _font
	s.font_size = size
	s.font_color = GOLD
	s.outline_size = maxi(size / 6, 6)
	s.outline_color = Color(0.45, 0.08, 0.36, 0.95)
	s.shadow_size = size / 8
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_offset = Vector2(0, size / 18.0)
	l.label_settings = s
	l.text = "Claire on the Sea"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _icon(px: int) -> TextureRect:
	var r := TextureRect.new()
	r.texture = Icon
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(px, px)
	r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(3)
	s.set_corner_radius_all(20)
	s.content_margin_left = 24
	s.content_margin_right = 24
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	s.shadow_color = Color(0, 0, 0, 0.3)
	s.shadow_size = 8
	return s


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(360, 66)
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", 30)
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, CREAM)
	b.add_theme_color_override("font_pressed_color", GOLD)
	b.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0.04))
	b.add_theme_constant_override("outline_size", 9)
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 24
	empty.content_margin_right = 24
	empty.content_margin_top = 10
	empty.content_margin_bottom = 10
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, empty)
	_plank(b)
	b.pressed.connect(action)
	b.mouse_entered.connect(b.grab_focus)
	return b


## Tábua de madeira velha desenhada atrás do texto do botão; cada uma sai diferente.
func _plank(b: Button) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = PlankShader
	mat.set_shader_parameter("seed", float(_planks.size()) * 1.37 + 0.31)
	mat.set_shader_parameter("margin", PLANK_MARGIN)
	var r := ColorRect.new()
	r.name = "Tabua"
	r.material = mat
	r.show_behind_parent = true
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.offset_left = -PLANK_MARGIN
	r.offset_top = -PLANK_MARGIN
	r.offset_right = PLANK_MARGIN
	r.offset_bottom = PLANK_MARGIN
	r.resized.connect(func() -> void: mat.set_shader_parameter("rect_size", r.size))
	b.add_child(r)
	_planks.append({"button": b, "mat": mat, "hot": 0.0, "press": 0.0, "paint": 0.0})


func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	var s := _style(Color(0.02, 0.1, 0.15, 0.86), Color(1, 0.86, 0.45, 0.5))
	s.content_margin_left = 36
	s.content_margin_right = 36
	s.content_margin_top = 26
	s.content_margin_bottom = 26
	p.add_theme_stylebox_override("panel", s)
	p.custom_minimum_size = Vector2(640, 0)
	return p


func _text(text: String, size := 24, color := Color(1, 1, 1)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


# --- menu ---

func _build_menu() -> void:
	_menu = Control.new()
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.visible = false
	add_child(_menu)
	# escurece o jogo parado atrás do menu
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.04, 0.08, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 26)
	center.add_child(col)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 24)
	head.add_child(_icon(120))
	head.add_child(_title_label(76))
	col.add_child(head)

	_main_buttons = VBoxContainer.new()
	_main_buttons.add_theme_constant_override("separation", 16)
	_main_buttons.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_main_buttons.add_child(_button("Continuar", close))
	_main_buttons.add_child(_button("Opções", func() -> void: _show_page(_options)))
	_main_buttons.add_child(_button("Sobre", func() -> void: _show_page(_about)))
	_main_buttons.add_child(_button("Sair", func() -> void: get_tree().quit()))
	col.add_child(_main_buttons)

	_options = _build_options()
	_options.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(_options)
	_about = _build_about()
	_about.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(_about)

	# o X do mapa do tesouro, por cima de tudo, à esquerda da opção escolhida
	_marker = ColorRect.new()
	_marker.name = "MarcadorTesouro"
	var mm := ShaderMaterial.new()
	mm.shader = MarkerShader
	_marker.material = mm
	_marker.size = Vector2(106, 68)
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.visible = false
	_menu.add_child(_marker)
	_show_page(_main_buttons)


func _slider(min_v: float, max_v: float, step: float, value: float, on_change: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(300, 40)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.18)
	track.set_corner_radius_all(6)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	var fill := track.duplicate() as StyleBoxFlat
	fill.bg_color = MAGENTA
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	var knob := GradientTexture2D.new()
	knob.width = 26
	knob.height = 26
	knob.fill = GradientTexture2D.FILL_RADIAL
	knob.fill_from = Vector2(0.5, 0.5)
	knob.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.78, 0.86, 0.95])
	g.colors = PackedColorArray([GOLD, GOLD, Color(1, 1, 1), Color(1, 1, 1, 0)])
	knob.gradient = g
	s.add_theme_icon_override("grabber", knob)
	s.add_theme_icon_override("grabber_highlight", knob)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(on_change)
	return s


func _check(value: bool, on_change: Callable) -> Button:
	var b := _button("", func() -> void: pass)
	b.toggle_mode = true
	b.button_pressed = value
	b.custom_minimum_size = Vector2(190, 50)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_size_override("font_size", 22)
	b.text = "Ligado" if value else "Desligado"
	b.toggled.connect(func(on: bool) -> void:
		b.text = "Ligado" if on else "Desligado"
		on_change.call(on))
	return b


func _build_options() -> Control:
	var panel := _panel()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	panel.add_child(col)
	var h := _text("Opções", 38, GOLD)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(h)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 30)
	grid.add_theme_constant_override("v_separation", 16)
	col.add_child(grid)

	grid.add_child(_text("Volume"))
	grid.add_child(_slider(0.0, 1.0, 0.05, _settings.volume, func(v: float) -> void: _set_option("volume", v)))
	grid.add_child(_text("Sensibilidade do mouse"))
	grid.add_child(_slider(0.25, 2.5, 0.05, _settings.sensitivity, func(v: float) -> void: _set_option("sensitivity", v)))
	grid.add_child(_text("Inverter mouse (vertical)"))
	grid.add_child(_check(_settings.invert_y, func(v: bool) -> void: _set_option("invert_y", v)))
	grid.add_child(_text("Tela cheia  (F11)"))
	grid.add_child(_check(_settings.fullscreen, func(v: bool) -> void: _set_option("fullscreen", v)))

	var back := _button("Voltar", func() -> void: _show_page(_main_buttons))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(back)
	return panel


func _build_about() -> Control:
	var panel := _panel()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	panel.add_child(col)
	var h := _text("Sobre", 38, GOLD)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(h)
	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.fit_content = true
	body.custom_minimum_size = Vector2(620, 0)
	body.add_theme_font_size_override("normal_font_size", 21)
	body.add_theme_font_size_override("bold_font_size", 21)
	body.text = """A Claire está numa ilha no meio do mar. Explore a praia, nade, mergulhe entre corais e tubarões mansos e encontre as conchas escondidas. Quem sabe você não encontra uma sereia?

[b]Controles[/b]
WASD andar · Mouse olhar · Shift correr · Espaço pular / subir · Ctrl mergulhar · Roda do mouse zoom · Esc pausa · ' ou F1 abre o console · F11 tela cheia

[b]Créditos[/b]
Modelo da Claire: Mini Characters, de Kenney (kenney.nl, CC0)
Ilha, mar, céu, animais, sons e música gerados por código
Feito com Godot Engine 4.7"""
	col.add_child(body)
	var back := _button("Voltar", func() -> void: _show_page(_main_buttons))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(back)
	return panel


func _show_page(page: Control) -> void:
	for p in [_main_buttons, _options, _about]:
		p.visible = p == page
	if _marker:
		_marker.visible = false
	_focus_first(page)


# --- tábuas e marcador (rodam com o jogo parado) ---

func _process(delta: float) -> void:
	if not _menu.visible:
		return
	_time += delta
	var k := 1.0 - exp(-delta * 12.0)
	for pl in _planks:
		var b: Button = pl.button
		if not b.is_visible_in_tree():
			continue
		var mode := b.get_draw_mode()
		var hovered := mode == BaseButton.DRAW_HOVER or mode == BaseButton.DRAW_HOVER_PRESSED
		var held := mode == BaseButton.DRAW_PRESSED or mode == BaseButton.DRAW_HOVER_PRESSED
		var target := {
			"hot": 1.0 if b.has_focus() or hovered else 0.0,
			"press": 1.0 if held and not b.toggle_mode else 0.0,
			"paint": 1.0 if b.toggle_mode and b.button_pressed else 0.0,
		}
		for key in target:
			var v := lerpf(pl[key], target[key], k)
			if absf(v - float(pl[key])) > 0.0001:
				pl[key] = v
				(pl.mat as ShaderMaterial).set_shader_parameter(key, v)
	_update_marker(delta)


## O X fica à esquerda da opção escolhida (nas Opções, à esquerda do nome da
## linha) e desliza até a próxima quando a escolha muda.
func _update_marker(delta: float) -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f == null or not _menu.is_ancestor_of(f) or not f.is_visible_in_tree():
		_marker.visible = false
		return
	var anchor: Control = f
	var parent := f.get_parent()
	if parent is GridContainer and f.get_index() > 0:
		anchor = parent.get_child(f.get_index() - 1) as Control
	var r := anchor.get_global_rect()
	var target := Vector2(r.position.x - _marker.size.x - 8.0, r.get_center().y - _marker.size.y * 0.5)
	if not _marker.visible:
		_marker_pos = target
		_marker.visible = true
	_marker_pos = _marker_pos.lerp(target, 1.0 - exp(-delta * 14.0))
	_marker.global_position = _marker_pos + Vector2(3.0 * sin(_time * 5.0), 0.0)


func _focus_first(page: Control) -> void:
	for c in page.find_children("*", "Slider", true, false) + page.find_children("*", "BaseButton", true, false):
		(c as Control).call_deferred("grab_focus")
		return


func _set_option(key: String, value: Variant) -> void:
	_settings[key] = value
	Settings.apply(_settings, world.player)
	Settings.save_values(_settings)
