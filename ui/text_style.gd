extends RefCounted
## Letra de todos os textos do jogo, menos o console (que precisa de letra de
## largura fixa). São duas fontes:
## - a Clarigrafia (ui/fonts/Clarigrafia.ttf), a padrão, gerada por
##   tools/make_font.py a partir de uma amostra de caligrafia; é também a fonte
##   padrão do projeto (gui/theme/custom_font);
## - a Clarileitura (ui/fonts/Clarileitura.ttf), a letra fácil de ler, feita por
##   tools/make_font_leitura.py a partir da Andika; liga-se no menu Opções
##   (Letra) ou no console com /fonte leitura, e a escolha fica salva nas
##   opções (user://opcoes.cfg).
## As duas têm o mesmo tamanho aparente, então os tamanhos em pixels do jogo
## servem para qualquer uma.
## A letra é sempre preta, cor de tinta. Onde o texto fica por cima do jogo (HUD,
## abertura, título do menu) ela ganha um halo creme fino para não sumir em fundo
## escuro; em papel ou madeira vai sem halo.

const Settings := preload("res://ui/settings.gd")

const CLARIGRAFIA := preload("res://ui/fonts/Clarigrafia.ttf")
const CLARILEITURA := preload("res://ui/fonts/Clarileitura.ttf")
const DEFAULT_FONT := "clarigrafia"
## nome -> fonte e quanto o "engrossar" vale nela (a Clarigrafia tem o traço fino
## de pena e precisa de mais; a Clarileitura já tem o traço firme), com o nome
## completo (console) e o curto (menu Opções).
const FONTS := {
	"clarigrafia": {"font": CLARIGRAFIA, "embolden": 1.0, "title": "Clarigrafia (caligrafia, a padrão)", "short": "Caligrafia"},
	"leitura": {"font": CLARILEITURA, "embolden": 0.45, "title": "Clarileitura (letra fácil de ler)", "short": "Fácil de ler"},
}
const SETTING := "fonte"
## Lugares de fonte que os textos do jogo usam (Label, Button, RichTextLabel...).
const FONT_SLOTS := ["font", "normal_font", "bold_font", "italics_font", "bold_italics_font", "mono_font"]

const INK := Color(0.06, 0.045, 0.035)
const HALO := Color(1.0, 0.96, 0.86, 0.9)

## A fonte em uso e o nome dela (chave de FONTS).
static var font: Font = CLARIGRAFIA
static var font_name := DEFAULT_FONT

## Versões engrossadas da fonte em uso, por quanto engrossam (0.6 = negrito).
static var _emboldened := {}


static func _static_init() -> void:
	var saved := str(Settings.load_value(SETTING, DEFAULT_FONT))
	if saved != DEFAULT_FONT and FONTS.has(saved):
		_select(saved)


## A fonte engrossada: amount é para a Clarigrafia; na Clarileitura engrossa menos.
## Quem a usa não precisa fazer nada quando a fonte troca.
static func emboldened(amount: float) -> FontVariation:
	if not _emboldened.has(amount):
		var v := FontVariation.new()
		_emboldened[amount] = v
		_fit_variation(v, amount)
	return _emboldened[amount]


## Negrito (para o [b] dos textos longos): a mesma letra engrossada.
static func bold() -> FontVariation:
	return emboldened(0.6)


static func _fit_variation(v: FontVariation, amount: float) -> void:
	v.base_font = font
	v.variation_embolden = amount * float(FONTS[font_name].embolden)


static func _select(name: String) -> void:
	font_name = name
	font = FONTS[name].font
	for amount in _emboldened:
		_fit_variation(_emboldened[amount], amount)
	# os controles que não têm fonte própria usam a do tema padrão
	var theme := ThemeDB.get_default_theme()
	if theme:
		theme.default_font = font
	ThemeDB.fallback_font = font


## Troca a fonte de todos os textos do jogo, inclusive os que já estão na tela, e
## salva a escolha. Devolve false se o nome não existe.
static func use_font(name: String, tree: SceneTree) -> bool:
	if not FONTS.has(name):
		return false
	var old := font
	_select(name)
	Settings.save_value(SETTING, name)
	if tree and old != font:
		_swap(tree.root, old, font)
		tree.root.propagate_notification(Control.NOTIFICATION_THEME_CHANGED)
	return true


static func _swap(n: Node, old: Font, new: Font) -> void:
	if n is Control:
		var c := n as Control
		for slot in FONT_SLOTS:
			if c.has_theme_font_override(slot) and c.get_theme_font(slot) == old:
				c.add_theme_font_override(slot, new)
		if c is Label and (c as Label).label_settings and (c as Label).label_settings.font == old:
			(c as Label).label_settings.font = new
	elif n is Label3D and (n as Label3D).font == old:
		(n as Label3D).font = new
	for child in n.get_children(true):
		_swap(child, old, new)


## Põe a letra preta num Label, Button ou RichTextLabel; halo é a largura do
## contorno creme em pixels (0 = sem halo).
static func apply(c: Control, halo := 0) -> void:
	var halo_color := HALO if halo > 0 else Color(HALO, 0.0)
	if c is Label and (c as Label).label_settings:
		var s := (c as Label).label_settings
		s.font = font
		s.font_color = INK
		s.outline_size = halo
		s.outline_color = halo_color
		s.shadow_color = Color(0, 0, 0, 0)
		return
	if c is RichTextLabel:
		c.add_theme_font_override("normal_font", font)
		c.add_theme_font_override("bold_font", bold())
		c.add_theme_color_override("default_color", INK)
	else:
		c.add_theme_font_override("font", font)
		for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			c.add_theme_color_override(state, INK)
		c.add_theme_color_override("font_disabled_color", Color(INK, 0.5))
	c.add_theme_color_override("font_outline_color", halo_color)
	c.add_theme_constant_override("outline_size", halo)
	c.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
