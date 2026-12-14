extends Control
## Minimapa redondo no canto de cima à esquerda, no estilo do GTA: o mapa gira
## junto com a câmera (o alto do círculo é para onde ela olha), a seta no meio é
## a Claire apontando para onde ela está virada e o "N" corre pela borda
## marcando o norte. Afasta o zoom quando ela corre, voa ou sobe no farol.
##
## O /canto-da-sereia liga a marca da sereia: um disco coral com uma nota de
## música e ondas de som saindo dele. Se ela está fora do círculo (a casa dela
## fica a mais de 245 m do centro), a marca fica no aro, apontando para ela.
##
## O desenho do mapa é feito uma vez só, em bake() (pode rodar numa thread):
## mar com a cor mudando com a fundura, espuma na beira, areia, capim, morros
## com sombra de relevo, e as construções (píer, cabana, farol) por cima.

const MapShader := preload("res://ui/minimap.gdshader")
const TextStyle := preload("res://ui/text_style.gd")

## O mapa cobre de -MAP_HALF a +MAP_HALF metros em x e em z (a ilha e a ilhota).
const MAP_HALF := 192.0
const MAP_PX := 768
## Diâmetro do minimapa na tela (na resolução base de 1600×900) e margem do canto.
const DIAMETER := 230.0
const MARGIN := 20.0
## Metros do centro até a borda: andando, e o máximo afastado.
const ZOOM_NEAR := 55.0
const ZOOM_FAR := 140.0
## Nível do mar usado no desenho (a maré sobe e desce em volta dele).
const SEA := 0.07

const DEEP := Color(0.1, 0.2, 0.3)
const MID := Color(0.15, 0.35, 0.46)
const SHALLOW := Color(0.3, 0.62, 0.64)
const FOAM := Color(0.78, 0.88, 0.85)
const SAND := Color(0.82, 0.74, 0.55)
const GRASS := Color(0.37, 0.5, 0.27)
const HILL := Color(0.25, 0.37, 0.2)
## Marca da sereia: coral (do cabelo ruivo dela), contorno escuro e nota branca.
const MARK := Color(0.95, 0.36, 0.26)
const MARK_EDGE := Color(0.05, 0.06, 0.07)
## Marca de missão: disco dourado com um "!".
const QUEST := Color(1.0, 0.76, 0.18)
## Espessura do aro (a mesma do shader), em fração do raio.
const RIM := 0.06

## A Claire (de onde vêm a posição, o giro da câmera e para onde ela olha), o
## mar (sea.gd: level(), para afastar o zoom quando ela está no alto), a sereia
## (marca do /canto-da-sereia) e a missão do farol (marca "!"; pode chegar depois).
var player: CharacterBody3D
var sea: Node3D
var mermaid: Node3D
var mission: Node
## Imagem feita por bake().
var map_image: Image
## Mostra onde está a sereia (/canto-da-sereia).
var show_mermaid := false

var _mat: ShaderMaterial
var _arrow: Control
var _north: Control
var _radius := ZOOM_NEAR
## As marcas ("sereia" e "missao"): o Control de cada uma, se está presa no aro
## (o lugar está fora do círculo) e para que lado fica.
var _marks := {}
var _mark_time := 0.0


## Desenha o mapa. `shapes` são as construções vistas de cima, na ordem em que
## são pintadas: {"rect": [centro (x, z), meia largura, meio comprimento, giro],
## "color", "edge"} ou {"disk": [centro, raio], "color", "edge"}; "edge" é a
## cor do contorno de 0,4 m (opcional).
static func bake(terrain: Node, shapes: Array) -> Image:
	var n := MAP_PX
	var step := MAP_HALF * 2.0 / n
	var heights := PackedFloat32Array()
	heights.resize(n * n)
	for j in n:
		var z := -MAP_HALF + (j + 0.5) * step
		for i in n:
			heights[j * n + i] = terrain.height(-MAP_HALF + (i + 0.5) * step, z)

	var data := PackedByteArray()
	data.resize(n * n * 3)
	for j in n:
		for i in n:
			var k := j * n + i
			var h := heights[k]
			var c: Color
			if h < SEA:
				var depth := SEA - h
				c = SHALLOW.lerp(MID, smoothstep(0.3, 3.5, depth)).lerp(DEEP, smoothstep(4.0, 16.0, depth))
				c = c.lerp(FOAM, (1.0 - smoothstep(0.0, 0.35, depth)) * 0.7)
			else:
				c = SAND.lerp(GRASS, smoothstep(1.9, 3.0, h)).lerp(HILL, smoothstep(4.5, 8.5, h))
				# sombra de relevo com luz vindo do noroeste (alto à esquerda do mapa)
				var dx := heights[j * n + mini(i + 1, n - 1)] - heights[j * n + maxi(i - 1, 0)]
				var dz := heights[mini(j + 1, n - 1) * n + i] - heights[maxi(j - 1, 0) * n + i]
				c *= 1.0 + clampf(-(dx + dz) * 0.9, -0.22, 0.22)
			data[k * 3] = int(clampf(c.r, 0.0, 1.0) * 255.0)
			data[k * 3 + 1] = int(clampf(c.g, 0.0, 1.0) * 255.0)
			data[k * 3 + 2] = int(clampf(c.b, 0.0, 1.0) * 255.0)

	for s in shapes:
		if s.has("edge"):
			_paint(data, s, 0.4, s.edge)
		_paint(data, s, 0.0, s.color)
	return Image.create_from_data(n, n, false, Image.FORMAT_RGB8, data)


## Pinta uma forma no mapa, crescida de `grow` metros para fazer o contorno.
static func _paint(data: PackedByteArray, s: Dictionary, grow: float, color: Color) -> void:
	var n := MAP_PX
	var step := MAP_HALF * 2.0 / n
	var c: Vector2
	var reach: float
	if s.has("rect"):
		c = s.rect[0]
		reach = Vector2(s.rect[1], s.rect[2]).length() + grow
	else:
		c = s.disk[0]
		reach = s.disk[1] + grow
	var i0 := maxi(int((c.x - reach + MAP_HALF) / step), 0)
	var i1 := mini(int((c.x + reach + MAP_HALF) / step) + 1, n - 1)
	var j0 := maxi(int((c.y - reach + MAP_HALF) / step), 0)
	var j1 := mini(int((c.y + reach + MAP_HALF) / step) + 1, n - 1)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var d := Vector2(-MAP_HALF + (i + 0.5) * step, -MAP_HALF + (j + 0.5) * step) - c
			var inside := false
			if s.has("rect"):
				# volta o ponto para o sistema da forma (giro em volta do eixo vertical)
				var a: float = s.rect[3]
				var lx := d.x * cos(a) - d.y * sin(a)
				var lz := d.x * sin(a) + d.y * cos(a)
				inside = absf(lx) <= s.rect[1] + grow and absf(lz) <= s.rect[2] + grow
			else:
				inside = d.length() <= s.disk[1] + grow
			if inside:
				var k := (j * n + i) * 3
				data[k] = int(color.r * 255.0)
				data[k + 1] = int(color.g * 255.0)
				data[k + 2] = int(color.b * 255.0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2(MARGIN, MARGIN)
	size = Vector2(DIAMETER, DIAMETER)

	var tex := ImageTexture.create_from_image(map_image)
	_mat = ShaderMaterial.new()
	_mat.shader = MapShader
	_mat.set_shader_parameter("map_tex", tex)
	_mat.set_shader_parameter("map_half", MAP_HALF)
	var disc := ColorRect.new()
	disc.material = _mat
	disc.set_anchors_preset(Control.PRESET_FULL_RECT)
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(disc)

	# a Claire: seta clara com contorno escuro, sempre no meio
	_arrow = Control.new()
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.position = size * 0.5
	_arrow.draw.connect(_draw_arrow)
	add_child(_arrow)

	# "N" num disquinho claro em cima do aro
	_north = Control.new()
	_north.size = Vector2(22, 22)
	_north.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_north.draw.connect(func() -> void: _north.draw_circle(_north.size * 0.5, 10.5, Color(0.95, 0.91, 0.8, 0.95)))
	add_child(_north)
	var letter := Label.new()
	letter.text = "N"
	var ls := LabelSettings.new()
	ls.font_size = 15
	letter.label_settings = ls
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	letter.set_anchors_preset(Control.PRESET_FULL_RECT)
	letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	TextStyle.apply(letter)
	_north.add_child(letter)

	# a missão e a sereia, por cima do mapa e embaixo da seta da Claire
	for kind in ["missao", "sereia"]:
		var m := Control.new()
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.visible = false
		m.draw.connect(_draw_mark.bind(kind))
		add_child(m)
		move_child(m, _arrow.get_index())
		_marks[kind] = {"node": m, "on_rim": false, "dir": Vector2.UP}


## A sereia: disco coral com uma nota de música e duas ondas de som saindo. A
## missão: disco dourado com um "!". No aro, uma pontinha mostra para que lado fica.
func _draw_mark(kind: String) -> void:
	var mk: Dictionary = _marks[kind]
	var c: Control = mk.node
	var col := MARK if kind == "sereia" else QUEST
	var on_rim: bool = mk.on_rim
	var waves := 9.0 if on_rim else 15.0
	for i in 2:
		var ph := fposmod(_mark_time * 0.7 + i * 0.5, 1.0)
		c.draw_arc(Vector2.ZERO, 8.0 + ph * waves, 0.0, TAU, 40, Color(col, (1.0 - ph) * 0.85), 2.0, true)
	if on_rim:
		var d: Vector2 = mk.dir
		var side := Vector2(-d.y, d.x)
		var tip := PackedVector2Array([d * 15.5, d * 6.0 + side * 6.5, d * 6.0 - side * 6.5])
		c.draw_colored_polygon(tip, MARK_EDGE)
		tip = PackedVector2Array([d * 13.0, d * 6.0 + side * 4.8, d * 6.0 - side * 4.8])
		c.draw_colored_polygon(tip, col)
	c.draw_circle(Vector2(0, 1.2), 9.0, Color(0, 0, 0, 0.35))
	c.draw_circle(Vector2.ZERO, 9.0, MARK_EDGE)
	c.draw_circle(Vector2.ZERO, 7.5, col)
	if kind == "sereia":
		# nota de música
		var white := Color(1.0, 0.98, 0.94)
		c.draw_circle(Vector2(-1.4, 2.6), 2.3, white)
		c.draw_line(Vector2(0.7, 2.6), Vector2(0.7, -4.6), white, 1.5, true)
		c.draw_line(Vector2(0.7, -4.6), Vector2(3.6, -2.4), white, 1.5, true)
	else:
		# "!"
		c.draw_line(Vector2(0, -4.8), Vector2(0, 1.2), MARK_EDGE, 2.6, true)
		c.draw_circle(Vector2(0, 4.0), 1.5, MARK_EDGE)


func _draw_arrow() -> void:
	var pts := PackedVector2Array([Vector2(0, -11), Vector2(8.5, 9), Vector2(0, 4.5), Vector2(-8.5, 9)])
	# sombra, seta e contorno
	var shadow := PackedVector2Array()
	for p in pts:
		shadow.append(p + Vector2(0, 1.5))
	_arrow.draw_colored_polygon(shadow, Color(0, 0, 0, 0.35))
	_arrow.draw_colored_polygon(pts, Color(0.96, 0.96, 0.96))
	pts.append(pts[0])
	_arrow.draw_polyline(pts, Color(0.05, 0.06, 0.07), 1.6, true)


func _process(delta: float) -> void:
	if player == null or sea == null:
		return
	var cam_yaw: float = player.camera_rig.rotation.y
	var face: float = player.model.rotation.y

	# zoom: afasta com a velocidade e com a altura (no farol, voando)
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	var high: float = player.global_position.y - sea.level() - 2.0
	var want := ZOOM_NEAR + clampf(speed - 4.0, 0.0, 30.0) * 2.4 + clampf(high, 0.0, 60.0) * 0.8
	_radius = lerpf(_radius, clampf(want, ZOOM_NEAR, ZOOM_FAR), 1.0 - exp(-1.5 * delta))

	_mat.set_shader_parameter("center", Vector2(player.global_position.x, player.global_position.z))
	_mat.set_shader_parameter("yaw", cam_yaw)
	_mat.set_shader_parameter("radius_m", _radius)
	# a seta gira o quanto a Claire está virada em relação à câmera
	_arrow.rotation = cam_yaw - face
	# o norte (-z do mundo) na tela, em cima do aro
	var r := DIAMETER * 0.5
	var dir := Vector2(sin(cam_yaw), -cos(cam_yaw))
	_north.position = Vector2(r, r) + dir * r * 0.97 - _north.size * 0.5

	_mark_time += delta
	_update_mark("sereia", show_mermaid and mermaid != null, mermaid.global_position if mermaid else Vector3.ZERO, cam_yaw, player.global_position)
	var quest: bool = mission != null and mission.marker_visible()
	_update_mark("missao", quest, mission.marker_position() if quest else Vector3.ZERO, cam_yaw, player.global_position)


## Põe uma marca no minimapa, com o mesmo giro e zoom do mapa
## (o inverso da conta do minimap.gdshader).
func _update_mark(kind: String, on: bool, target: Vector3, cam_yaw: float, at: Vector3) -> void:
	var mk: Dictionary = _marks[kind]
	var c: Control = mk.node
	c.visible = on
	if not on:
		return
	var d := Vector2(target.x - at.x, target.z - at.z)
	var right := Vector2(cos(cam_yaw), -sin(cam_yaw))
	var fwd := Vector2(-sin(cam_yaw), -cos(cam_yaw))
	var r_in := 1.0 - RIM
	# p: posição no círculo, de -1 a 1 (y para baixo)
	var p := Vector2(d.dot(right), -d.dot(fwd)) * (r_in / _radius)
	var r := DIAMETER * 0.5
	var limit := r_in - 11.0 / r
	mk.on_rim = p.length() > limit
	if mk.on_rim:
		mk.dir = p.normalized()
		p = mk.dir * limit
	c.position = Vector2(r, r) + p * r
	c.queue_redraw()
