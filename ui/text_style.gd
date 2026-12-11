extends RefCounted
## Letra de todos os textos do jogo, menos o console (que precisa de letra de
## largura fixa): a Clarigrafia (ui/fonts/Clarigrafia.ttf), gerada por
## tools/make_font.py a partir de uma amostra de caligrafia. Ela é também a fonte
## padrão do projeto (gui/theme/custom_font).
## A letra é sempre preta, cor de tinta. Onde o texto fica por cima do jogo (HUD,
## abertura, título do menu) ela ganha um halo creme fino para não sumir em fundo
## escuro; em papel ou madeira vai sem halo.

const FONT := preload("res://ui/fonts/Clarigrafia.ttf")
const INK := Color(0.06, 0.045, 0.035)
const HALO := Color(1.0, 0.96, 0.86, 0.9)

static var _bold: FontVariation


## Negrito (para o [b] dos textos longos): a mesma letra engrossada.
static func bold() -> FontVariation:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = FONT
		_bold.variation_embolden = 0.6
	return _bold


## Põe a letra preta num Label, Button ou RichTextLabel; halo é a largura do
## contorno creme em pixels (0 = sem halo).
static func apply(c: Control, halo := 0) -> void:
	var halo_color := HALO if halo > 0 else Color(HALO, 0.0)
	if c is Label and (c as Label).label_settings:
		var s := (c as Label).label_settings
		s.font = FONT
		s.font_color = INK
		s.outline_size = halo
		s.outline_color = halo_color
		s.shadow_color = Color(0, 0, 0, 0)
		return
	if c is RichTextLabel:
		c.add_theme_font_override("normal_font", FONT)
		c.add_theme_font_override("bold_font", bold())
		c.add_theme_color_override("default_color", INK)
	else:
		c.add_theme_font_override("font", FONT)
		for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			c.add_theme_color_override(state, INK)
		c.add_theme_color_override("font_disabled_color", Color(INK, 0.5))
	c.add_theme_color_override("font_outline_color", halo_color)
	c.add_theme_constant_override("outline_size", halo)
	c.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
