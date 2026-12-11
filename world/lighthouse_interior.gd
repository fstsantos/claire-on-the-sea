extends StaticBody3D
## Dentro do farol: o esconderijo do velho Capitão Barba-Ruiva, pirata aposentado
## que virou faroleiro.
##  - Térreo, a taverna: mesa-barril com garrafas vazias, vela acesa numa garrafa,
##    canecas, cartas, dados, moedas e o mapa do tesouro; barril de rum deitado com
##    torneira, caixote de garrafas, âncora, rolo de corda, balas de canhão, a
##    velha bandeira pirata pendurada numa verga, o timão do navio do capitão
##    (o "Macacos Me Mordam") com a tabuleta do nome, a carranca de macaco entalhada
##    numa prateleira e uma mensagem numa garrafa.
##  - 1º andar, a cabine do capitão: rede com o chapéu de três pontas, escrivaninha
##    com diário de bordo, pena e tinteiro, luneta, navio na garrafa e vela; mapa
##    preso na parede por um punhal, baú, botas e o papagaio (a arara) no poleiro,
##    que vira a cabeça para olhar a Claire e grita quando ela chega.
##  - 2º andar, o paiol: canhão apontado para a janela, balas, barris de pólvora,
##    barril com sabres e remos, rede de pesca com boias de vidro pendurada no vão
##    da escada e o baú do tesouro aberto, com ouro, joias e um colar de pérolas.
## O farol está abandonado há muito tempo: teias de aranha, pó, umidade, mofo,
## reboco caindo e coisas largadas (lighthouse_decay.gd). O pó por cima dos
## móveis é uma segunda passada nos materiais (world/dust_overlay.gdshader); no
## vidro, que é transparente, ele vai pintado nos vértices virados para cima.
## Tudo por código. As peças de um mesmo material vão numa malha só (poucas
## chamadas de desenho). A colisão fica na camada 2, como os guarda-corpos: a
## Claire bate nos móveis e a câmera passa por eles sem pular.
## Coordenadas locais do farol: ângulo em graus de +X para +Z, a porta em 270°,
## a escada sobe colada na parede a partir de 0° em cada andar.

const Props := preload("res://world/props.gd")
const BirdMesh := preload("res://world/bird_mesh.gd")
const BirdSpecies := preload("res://world/bird_species.gd")
const AudioGen := preload("res://world/audio_gen.gd")
const FlagShader := preload("res://world/jolly_roger.gdshader")
const MonkeyScene := preload("res://player/claire/monkey-figurehead.glb")
const WheelShader := preload("res://world/ship_wheel.gdshader")
const TextStyle := preload("res://ui/text_style.gd")
const Decay := preload("res://world/lighthouse_decay.gd")
const DustShader := preload("res://world/dust_overlay.gdshader")

const WOOD := Color(0.5, 0.34, 0.2)
const WOOD_DARK := Color(0.33, 0.21, 0.12)
const WOOD_LIGHT := Color(0.64, 0.5, 0.33)
const IRON := Color(0.17, 0.17, 0.18)
const PEWTER := Color(0.6, 0.6, 0.62)
const GOLD := Color(1.0, 0.76, 0.3)
const BRASS := Color(0.82, 0.6, 0.27)
const ROPE := Color(0.7, 0.57, 0.38)
const WAX := Color(0.94, 0.89, 0.75)
const PAPER := Color(0.92, 0.87, 0.72)
const LEATHER := Color(0.32, 0.17, 0.09)
const BLACK := Color(0.08, 0.07, 0.07)
const GLASS_COLORS := [Color(0.16, 0.44, 0.2, 0.62), Color(0.42, 0.22, 0.07, 0.68),
		Color(0.72, 0.84, 0.8, 0.36), Color(0.1, 0.26, 0.34, 0.6)]

## Perfis (raio, altura) das peças torneadas, de baixo para cima.
const BOTTLE := [Vector2(0, 0), Vector2(0.032, 0), Vector2(0.036, 0.006), Vector2(0.036, 0.17),
		Vector2(0.03, 0.198), Vector2(0.017, 0.218), Vector2(0.0125, 0.232), Vector2(0.012, 0.268),
		Vector2(0.015, 0.272), Vector2(0.015, 0.282), Vector2(0, 0.282)]
const GROG := [Vector2(0, 0), Vector2(0.04, 0), Vector2(0.05, 0.025), Vector2(0.053, 0.055),
		Vector2(0.047, 0.09), Vector2(0.03, 0.112), Vector2(0.014, 0.125), Vector2(0.013, 0.165),
		Vector2(0.016, 0.168), Vector2(0.016, 0.176), Vector2(0, 0.176)]
const TANKARD := [Vector2(0, 0), Vector2(0.042, 0), Vector2(0.044, 0.008), Vector2(0.04, 0.115),
		Vector2(0.045, 0.125), Vector2(0.036, 0.125), Vector2(0.034, 0.02), Vector2(0, 0.02)]
const GOBLET := [Vector2(0, 0), Vector2(0.04, 0), Vector2(0.04, 0.006), Vector2(0.009, 0.016),
		Vector2(0.007, 0.07), Vector2(0.034, 0.09), Vector2(0.045, 0.14), Vector2(0.04, 0.14),
		Vector2(0.03, 0.096), Vector2(0, 0.09)]
const CANDLE := [Vector2(0, 0), Vector2(0.012, 0), Vector2(0.012, 0.09), Vector2(0.007, 0.097), Vector2(0, 0.098)]
const FLAME := [Vector2(0, 0), Vector2(0.007, 0.006), Vector2(0.009, 0.016), Vector2(0.006, 0.03), Vector2(0, 0.045)]
## Quanto pó junta em cada material (a chama, o timão, que tem o próprio
## shader, e o "fresh", das coisas que chegaram há pouco, nada).
const DUST_PASS := {"wood": 0.8, "iron": 0.65, "old_brass": 0.6, "gold": 0.3, "cloth": 0.55,
		"rope": 0.55, "leather": 0.7, "matte": 0.65, "gem": 0.2}
## Pó no vidro, pintado nos vértices.
const DUST := Color(0.6, 0.57, 0.52)
const DUST_VERTEX := {"glass": 0.5}
const COIN := [Vector2(0, 0), Vector2(0.019, 0), Vector2(0.019, 0.004), Vector2(0, 0.004)]

## A Claire: o papagaio olha para ela e grita quando ela chega perto.
var player: Node3D

var _fh := 4.5
var _steps := 24
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _st := {}
var _dust_of := {}
var _mats := {}
var _candle_light: OmniLight3D
var _parrot := {}
var _time := 0.0
## Marcas de tempo: quando válido, muda a cor de cada vértice pela posição
## (madeira encardida, latão esverdeado, ferro enferrujado).
var _tint := Callable()


func build(lh) -> void:
	_fh = lh.FLOOR_H
	_steps = lh.STEPS
	_rng.seed = 1720
	_noise.seed = 1720
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.05
	_noise.fractal_octaves = 3
	collision_layer = 2
	collision_mask = 0
	_make_materials()
	_tavern(0.0)
	_cabin(_fh)
	_armory(_fh * 2.0)
	_stair_bottles()
	var decay := Decay.new()
	decay.name = "Abandono"
	add_child(decay)
	decay.build(self, lh)
	for key in _st:
		var mi := MeshInstance3D.new()
		mi.name = "Pecas_" + key
		mi.mesh = (_st[key] as SurfaceTool).commit()
		mi.material_override = _mats[key]
		if key == "flame" or key == "glass":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _process(delta: float) -> void:
	_time += delta
	if _candle_light:
		var f := 0.82 + 0.1 * sin(_time * 13.0) + 0.06 * sin(_time * 31.0 + 1.3) + 0.05 * sin(_time * 7.3)
		_candle_light.light_energy = 0.9 * f
	_update_parrot(delta)


# ---------------------------------------------------------------- térreo

func _tavern(y: float) -> void:
	# Mesa feita de barril, no tapete do meio, com dois barrilzinhos de banco.
	var tc := _p(205.0, 0.95, y + 0.022)
	_barrel(Transform3D(Basis(), tc), 0.7, 0.26, 0.29, WOOD_DARK)
	var top_y := tc.y + 0.745
	_lathe("wood", [Vector2(0, 0), Vector2(0.48, 0), Vector2(0.48, 0.045), Vector2(0, 0.045)],
			Transform3D(Basis(), tc + Vector3.UP * 0.7), WOOD, 24)
	_col_cyl(0.48, 0.75, tc)
	for deg in [150.0, 238.0]:
		var sp := tc + Vector3(cos(deg_to_rad(deg)), 0.0, sin(deg_to_rad(deg))) * 0.8
		sp.y = y
		_barrel(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), sp), 0.44, 0.17, 0.19, WOOD)
		_col_cyl(0.19, 0.44, sp)
	# Em cima da mesa: o mapa do tesouro, garrafas vazias, a vela numa garrafa...
	var map := _map_texture(31, Vector2(80, 62), Vector2(92, 50))
	var on_table := func(dx: float, dz: float) -> Vector3: return tc + Vector3(dx, 0.0, dz) + Vector3.UP * (top_y - tc.y)
	_plane(map, on_table.call(0.02, 0.05) + Vector3.UP * 0.002, Vector2(0.36, 0.27), 0.5)
	_compass(on_table.call(0.14, 0.12) + Vector3.UP * 0.003)
	_bottle(on_table.call(-0.25, -0.12), false, 0.0, 0)
	_bottle(on_table.call(-0.12, -0.3), false, 0.0, 1)
	_bottle(on_table.call(0.22, -0.2), true, 2.2, 0)
	var candle_base: Vector3 = on_table.call(-0.28, 0.16)
	_bottle(candle_base, false, 0.0, 0)
	_candle(candle_base + Vector3.UP * 0.266, true)
	_tankard(on_table.call(0.27, 0.05), 0.8)
	_tankard(on_table.call(-0.05, -0.22), 2.6)
	_dice(on_table.call(0.05, 0.3))
	_cards(on_table.call(-0.3, 0.02))
	for i in 6:
		_coin(on_table.call(_rng.randf_range(-0.1, 0.25), _rng.randf_range(0.15, 0.35)), Basis(Vector3.UP, _rng.randf() * TAU))

	# Canto do rum, embaixo da escada.
	_barrel(Transform3D(Basis(), _p(116.0, 2.5, y)), 0.85, 0.27, 0.31, WOOD)
	_col_cyl(0.31, 0.85, _p(116.0, 2.5, y))
	_tankard(_p(116.0, 2.45, y + 0.835), 1.0)
	_barrel(Transform3D(Basis(Vector3.UP, 0.7), _p(130.0, 2.5, y)), 0.85, 0.27, 0.31, WOOD_DARK)
	_col_cyl(0.31, 0.85, _p(130.0, 2.5, y))
	_rum_cask(146.0, y)
	_bottle_crate(163.0, 2.42, y)
	_bottle(_p(96.0, 2.25, y), false, 0.0, 1)
	_bottle(_p(100.0, 2.05, y), true, 0.4, 0)
	_bottle(_p(143.0, 1.85, y), true, 2.0, 1)
	_bottle(_p(171.0, 2.0, y), false, 0.0, 0)
	_balls(_p(178.0, 2.55, y), 3)
	_col_box(Vector3(0.5, 0.35, 0.5), Transform3D(_wall(178.0), _p(178.0, 2.55, y + 0.17)))

	# Parede livre entre a escada e a porta: âncora, bandeira, rolo de corda, timão.
	_anchor(197.0, y)
	_jolly_roger(221.0, y)
	_rope_coil(_p(236.0, 2.45, y), 0.24, 4.0)
	_wheel(248.0, y + 1.45)

	# Do outro lado da porta: a carranca de macaco e uma mensagem numa garrafa.
	_monkey_head(300.0, y)
	_message_bottle(_p(306.0, 2.8, y), 2.4)


func _rum_cask(deg: float, y: float) -> void:
	var inward := -_rad(deg)
	var r1 := 0.27
	var length := 0.7
	var start := _p(deg, 2.78, y + 0.12 + r1 * 0.95)
	_barrel(Transform3D(_along(inward), start), length, 0.24, r1, WOOD_DARK)
	# berço
	for t in [0.18, 0.82]:
		var c: Vector3 = start + inward * length * t
		c.y = y + 0.07
		_box("wood", Vector3(0.56, 0.14, 0.09), Transform3D(_wall(deg), c), WOOD)
	# torneira de latão na tampa da frente
	var cap := start + inward * length
	var a := cap + Vector3.DOWN * 0.13
	var b := a + inward * 0.07
	_rod("gold", a - inward * 0.02, b, 0.012, BRASS)
	_rod("gold", b, b + Vector3.DOWN * 0.05, 0.01, BRASS)
	_rod("gold", b + Vector3.UP * 0.005 - _tan(deg) * 0.03, b + Vector3.UP * 0.005 + _tan(deg) * 0.03, 0.007, BRASS)
	var mid := start + inward * length * 0.5
	mid.y = y + 0.33
	_col_box(Vector3(0.6, 0.66, length + 0.05), Transform3D(_wall(deg), mid))


func _bottle_crate(deg: float, r: float, y: float) -> void:
	var xf := Transform3D(_wall(deg), _p(deg, r, y))
	var size := Vector3(0.56, 0.3, 0.4)
	_box("wood", Vector3(size.x, 0.03, size.z), xf * Transform3D(Basis(), Vector3(0, 0.015, 0)), WOOD_LIGHT)
	for side in [-1.0, 1.0]:
		_box("wood", Vector3(size.x, size.y, 0.025), xf * Transform3D(Basis(), Vector3(0, size.y * 0.5, side * (size.z * 0.5 - 0.0125))), WOOD_LIGHT)
		_box("wood", Vector3(0.025, size.y, size.z), xf * Transform3D(Basis(), Vector3(side * (size.x * 0.5 - 0.0125), size.y * 0.5, 0)), WOOD_LIGHT)
	for i in 3:
		for j in 2:
			var local := Vector3((i - 1) * 0.17, 0.03, (j - 0.5) * 0.17)
			if i == 2 and j == 0:
				continue  # uma já foi bebida
			_bottle(xf * local, false, 0.0, 0, true)
	_col_box(size, xf * Transform3D(Basis(), Vector3(0, size.y * 0.5, 0)))


func _anchor(deg: float, y: float) -> void:
	# Âncora encostada na parede: o cepo toca a parede, as unhas ficam no chão.
	var xf := Transform3D(_wall(deg) * Basis(Vector3.RIGHT, -0.2), _p(deg, 2.62, y - 0.045))
	_rod("iron", xf * Vector3(0, 0.1, 0), xf * Vector3(0, 1.0, 0), 0.028, IRON)
	var ring := []
	for k in 17:
		var t := TAU * k / 16.0
		ring.append(Vector3(cos(t) * 0.075, 1.075 + sin(t) * 0.075, 0))
	_sweep("iron", ring, 0.014, IRON, 6, true, xf)
	_rod("iron", xf * Vector3(0, 0.9, -0.15), xf * Vector3(0, 0.9, 0.15), 0.022, IRON)
	for z in [-0.15, 0.15]:
		_sphere("iron", xf * Vector3(0, 0.9, z), 0.032, IRON, 8)
	var arm := []
	for k in 15:
		var t := deg_to_rad(lerpf(200.0, 340.0, k / 14.0))
		arm.append(Vector3(cos(t) * 0.36, 0.45 + sin(t) * 0.36, 0))
	_sweep("iron", arm, 0.026, IRON, 7, false, xf)
	for t in [deg_to_rad(200.0), deg_to_rad(340.0)]:
		var tip := Vector3(cos(t) * 0.36, 0.45 + sin(t) * 0.36, 0)
		var out := Vector3(cos(t), sin(t), 0).cross(Vector3.BACK).normalized()
		if out.y < 0.0:
			out = -out
		var fluke_basis := xf.basis * _along(out)
		_sphere("iron", xf * (tip + out * 0.05), 1.0, IRON, 6, Vector3(0.065, 0.09, 0.016), fluke_basis)
	_col_box(Vector3(0.8, 1.1, 0.25), Transform3D(_wall(deg), _p(deg, 2.72, y + 0.55)))


## Bandeira pirata velha pendurada numa verga gasta, presa na parede por dois
## ganchos de ferro e amarrada com corda nos ilhoses. O pano cai em dobras e
## despenca um pouco entre as amarras; o desenho, os furos e os rasgos ficam no
## shader (world/jolly_roger.gdshader).
func _jolly_roger(deg: float, y: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 221
	var w := 1.32
	var h := 0.88
	var xf := Transform3D(_wall(deg), _p(deg, 2.83, y + 2.08))
	var ties := 4.0
	var cloth := func(u: float, v: float) -> Vector3:
		var scallop := sin(PI * fposmod(u * ties, 1.0))
		var yy := -0.012 - v * h - 0.022 * scallop * scallop * (1.0 - v)
		var z := (0.012 + 0.03 * v) * (0.7 * sin(TAU * 3.4 * u + 0.6) + 0.3 * sin(TAU * 7.1 * u + 2.0 + 2.0 * v))
		z += 0.016 * (1.0 - v) * (1.0 - v) * cos(TAU * ties * u)
		z += 0.05 * smoothstep(0.7, 1.0, u) * smoothstep(0.55, 1.0, v)
		z -= 0.025 * v
		return Vector3((u - 0.5) * w, yy, z)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 40
	var ny := 20
	var e := 0.002
	for j in ny + 1:
		for i in nx + 1:
			var u := float(i) / nx
			var v := float(j) / ny
			var p: Vector3 = cloth.call(u, v)
			var du: Vector3 = cloth.call(u + e, v) - cloth.call(u - e, v)
			var dv: Vector3 = cloth.call(u, v + e) - cloth.call(u, v - e)
			# fundo das dobras e a faixa logo embaixo da verga mais escuros
			var ao := clampf(0.8 + (p.z + 0.025 * v) * 7.0, 0.5, 1.0) * (0.72 + 0.28 * smoothstep(0.0, 0.08, v))
			st.set_uv(Vector2(u, v))
			st.set_normal((xf.basis * dv.cross(du)).normalized())
			st.set_color(Color(ao, ao, ao))
			st.add_vertex(xf * p)
	for j in ny:
		for i in nx:
			var a := j * (nx + 1) + i
			for k in [a, a + 1, a + nx + 2, a, a + nx + 2, a + nx + 1]:
				st.add_index(k)
	var mat := ShaderMaterial.new()
	mat.shader = FlagShader
	mat.set_shader_parameter("aspect", w / h)
	var mi := MeshInstance3D.new()
	mi.name = "Bandeira"
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)

	# Verga: um pau velho, torto de leve, com um nó entalhado numa ponta, uma
	# argola de ferro e a outra ponta quebrada, lascada.
	_tint = _worn_wood
	var spar := xf * Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(-0.74, 0.0, 0.0))
	var prof := [Vector2(0, 0), Vector2(0.026, 0), Vector2(0.036, 0.01), Vector2(0.037, 0.028), Vector2(0.03, 0.04)]
	for k in 14:
		var hh := 0.06 + k * 0.1
		prof.append(Vector2(0.029 + 0.003 * sin(k * 1.7) + rng.randf_range(-0.001, 0.001), hh))
	prof.append_array([Vector2(0.027, 1.45), Vector2(0.02, 1.468), Vector2(0.008, 1.476), Vector2(0, 1.474)])
	_lathe("wood", prof, spar, WOOD_DARK.lerp(WOOD, 0.4), 10)
	for k in 4:
		var ang := TAU * k / 4.0 + 0.4
		var tip := spar * Vector3(cos(ang) * 0.012, 1.468 + rng.randf_range(0.005, 0.02), sin(ang) * 0.012)
		_sphere("wood", tip, 1.0, WOOD_LIGHT, 5, Vector3(0.003, 0.016, 0.003),
				spar.basis * Basis(Vector3(sin(ang), 0.0, -cos(ang)), 0.25))
	_tint = _rusty
	_lathe("iron", [Vector2(0.031, 0.05), Vector2(0.034, 0.053), Vector2(0.034, 0.082), Vector2(0.031, 0.085)], spar, IRON, 12)
	# ganchos de ferro saindo da parede, com a ponta virada para cima
	for gx in [-0.5, 0.5]:
		var wall_z := -(0.17 - (3.0 - sqrt(9.0 - gx * gx))) - 0.01
		var hook := [Vector3(gx, -0.05, wall_z), Vector3(gx, -0.05, -0.025)]
		for k in 9:
			var a := deg_to_rad(lerpf(-100.0, 60.0, k / 8.0))
			hook.append(Vector3(gx, sin(a) * 0.05, cos(a) * 0.05))
		_sweep("iron", hook, 0.009, IRON, 6, false, xf)
		_sphere("iron", xf * hook[hook.size() - 1], 0.012, IRON, 6)
		_lathe("iron", [Vector2(0, 0), Vector2(0.03, 0), Vector2(0.026, 0.008), Vector2(0, 0.01)],
				xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(gx, -0.05, wall_z + 0.005)), IRON, 10)
	# amarras de corda passando pelos ilhoses, uma delas com a ponta solta pendurada
	_tint = Callable()
	for k in 5:
		var tx := clampf(k * 0.25, 0.023, 0.977) * w - w * 0.5
		for turn in [-0.006, 0.006]:
			var loop := []
			for s2 in 13:
				var a := TAU * s2 / 12.0
				loop.append(Vector3(tx + turn, -0.014 + sin(a) * 0.046, cos(a) * 0.038))
			_sweep("rope", loop, 0.005, ROPE.darkened(0.1 + 0.15 * rng.randf()), 5, true, xf)
	var tail := []
	for k in 8:
		var t := k / 7.0
		tail.append(Vector3(-w * 0.5 + 0.03 - 0.03 * t + 0.01 * sin(t * 5.0), -0.05 - 0.3 * t, 0.04 + 0.015 * sin(t * 3.0)))
	_sweep("rope", tail, 0.005, ROPE.darkened(0.2), 5, false, xf)
	_sphere("rope", xf * (tail[tail.size() - 1] as Vector3), 1.0, ROPE.darkened(0.1), 5, Vector3(0.008, 0.02, 0.008))
	_tint = Callable()
	_col_box(Vector3(w, 0.95, 0.22), xf * Transform3D(Basis(), Vector3(0.0, -0.47, -0.06)))


## Timão do navio do capitão, pendurado meio torto na parede, pesado e grosso:
## aro de duas camadas de cambotas com as emendas desencontradas, cinta e pregos de
## latão, raios e punhos torneados, cubo com cintas de ferro e tampa de latão,
## mancal e placa de madeira aparafusados na parede e uma tabuleta com o nome do
## navio. A madeira é desenhada no shader ship_wheel.gdshader, com o veio seguindo
## cada peça e as marcas de tempo (sol, sal, verniz descascando, rachaduras,
## cupim, mossas, riscos, azinhavre e ferrugem escorridos). Na geometria: um punho
## quebrado e lascado, um prego faltando e outro trocado por um de ferro, um
## grampo de ferro segurando uma emenda, latão esverdeado, ferro enferrujado e a
## corda gasta no punho do rei (o de cima, que marca o leme no meio).
func _wheel(deg: float, yc: float) -> void:
	const HUB_R := 0.11
	const RIM_IN := 0.262
	const RIM_OUT := 0.346
	const RIM_H := 0.034
	const BAND := Vector2(0.294, 0.315)
	const SPOKES := 8
	var rng := RandomNumberGenerator.new()
	rng.seed = 248
	var base := Transform3D(_wall(deg), _p(deg, 2.83, yc))
	var xf := base * Transform3D(Basis(Vector3.BACK, 0.12), Vector3.ZERO)
	var ax := xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	var board := base * Transform3D(Basis(), Vector3(0, -0.7, -0.14))
	var wood := ShaderMaterial.new()
	wood.shader = WheelShader
	wood.set_shader_parameter("to_wheel", Projection(xf.affine_inverse()))
	wood.set_shader_parameter("hub_r", HUB_R)
	wood.set_shader_parameter("rim_in", RIM_IN)
	wood.set_shader_parameter("rim_out", RIM_OUT)
	wood.set_shader_parameter("rim_h", RIM_H)
	wood.set_shader_parameter("band_in", BAND.x)
	wood.set_shader_parameter("band_out", BAND.y)
	wood.set_shader_parameter("spokes", float(SPOKES))
	wood.set_shader_parameter("tilt", 0.12)
	wood.set_shader_parameter("board_center", Vector2(0, -0.7))
	_mats.wheel = wood
	var tone := func(lo: float, hi: float) -> Color: return Color.WHITE * rng.randf_range(lo, hi)

	# placa de madeira na parede com quatro parafusos, mancal torneado e o eixo
	_tint = Callable()
	_box("wheel", Vector3(0.3, 0.3, 0.06), base * Transform3D(Basis(), Vector3(0, 0, -0.145)), Color.WHITE * 0.8)
	_lathe("wheel", [Vector2(0, -0.116), Vector2(0.062, -0.116), Vector2(0.062, -0.09), Vector2(0.053, -0.081),
			Vector2(0.046, -0.072), Vector2(0, -0.072)], ax, Color.WHITE * 0.85, 24)
	_tint = _rusty
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var bolt := base * Vector3(c.x * 0.115, c.y * 0.115, -0.114)
		_box("iron", Vector3(0.036, 0.036, 0.004), Transform3D(base.basis, bolt), IRON)
		_lathe("iron", [Vector2(0, 0.0), Vector2(0.014, 0.0), Vector2(0.014, 0.008), Vector2(0, 0.008)],
				Transform3D(base.basis * Basis(Vector3.RIGHT, PI * 0.5), bolt), IRON, 6)
	_lathe("iron", [Vector2(0.061, -0.108), Vector2(0.066, -0.105), Vector2(0.066, -0.097), Vector2(0.061, -0.094)], ax, IRON, 24)
	_rod("iron", xf * Vector3(0, 0, -0.116), xf * Vector3(0, 0, 0.06), 0.024, IRON, 12)
	_lathe("iron", [Vector2(0.024, -0.075), Vector2(0.09, -0.075), Vector2(0.09, -0.066), Vector2(0.024, -0.066)], ax, IRON, 28)

	# cubo grosso com duas cintas de ferro (acima e abaixo dos raios) e a tampa de latão
	_tint = Callable()
	_lathe("wheel", [Vector2(0, -0.066), Vector2(0.094, -0.066), Vector2(0.106, -0.06), Vector2(HUB_R, -0.05),
			Vector2(HUB_R, 0.042), Vector2(0.105, 0.05), Vector2(0.096, 0.054), Vector2(0, 0.054)], ax, Color.WHITE * 0.82, 28)
	_tint = _rusty
	for zc in [-0.046, 0.038]:
		_lathe("iron", [Vector2(HUB_R - 0.002, zc - 0.007), Vector2(HUB_R + 0.004, zc - 0.005),
				Vector2(HUB_R + 0.004, zc + 0.005), Vector2(HUB_R - 0.002, zc + 0.007)], ax, IRON, 28)
	_tint = _old_brass
	_lathe("old_brass", [Vector2(0, 0.053), Vector2(0.088, 0.053), Vector2(0.091, 0.058), Vector2(0.086, 0.066),
			Vector2(0.068, 0.075), Vector2(0.04, 0.081), Vector2(0.016, 0.084), Vector2(0, 0.085)], ax, BRASS, 28)
	for k in SPOKES:
		var t := TAU * (k + 0.5) / SPOKES
		_sphere("old_brass", xf * Vector3(cos(t) * 0.078, sin(t) * 0.078, 0.07), 0.0058, BRASS, 6, Vector3(1, 1, 0.6), xf.basis)
	_tint = _rusty
	_lathe("iron", [Vector2(0, 0.083), Vector2(0.019, 0.083), Vector2(0.019, 0.096), Vector2(0.015, 0.1), Vector2(0, 0.1)], ax, IRON, 6)

	# aro: duas camadas de cambotas chanfradas, cada uma de um tom, com as emendas
	# da frente entre os raios e as de trás nos raios
	var ch := 0.007
	var front := [Vector2(RIM_IN, 0.0), Vector2(RIM_OUT, 0.0), Vector2(RIM_OUT, RIM_H - ch), Vector2(RIM_OUT - ch, RIM_H),
			Vector2(RIM_IN + ch, RIM_H), Vector2(RIM_IN, RIM_H - ch), Vector2(RIM_IN, 0.0)]
	var back := [Vector2(RIM_IN, -RIM_H + ch), Vector2(RIM_IN + ch, -RIM_H), Vector2(RIM_OUT - ch, -RIM_H),
			Vector2(RIM_OUT, -RIM_H + ch), Vector2(RIM_OUT, 0.0), Vector2(RIM_IN, 0.0), Vector2(RIM_IN, -RIM_H + ch)]
	_tint = Callable()
	for k in SPOKES:
		for layer in [[front, 0.5], [back, 0.0]]:
			var a0: float = PI * 0.5 + TAU * (k + layer[1]) / SPOKES + 0.004
			var a1: float = PI * 0.5 + TAU * (k + 1 + layer[1]) / SPOKES - 0.004
			_ring_arc("wheel", layer[0], a0, a1, 10, xf, tone.call(0.82, 1.06), Color.WHITE * 0.25)
	# cinta de latão na frente do aro e os pregos: um caiu (ficou o furo) e outro
	# foi trocado por um de ferro
	_tint = _old_brass
	_ring_arc("old_brass", [Vector2(BAND.x, RIM_H - 0.0005), Vector2(BAND.y, RIM_H - 0.0005), Vector2(BAND.y, RIM_H + 0.0032),
			Vector2(BAND.x, RIM_H + 0.0032), Vector2(BAND.x, RIM_H - 0.0005)], 0.0, TAU, 96, xf, BRASS, BRASS)
	var nail_r := (BAND.x + BAND.y) * 0.5
	for k in SPOKES:
		var t := PI * 0.5 + TAU * k / SPOKES
		for off in [-0.05, 0.05]:
			var pos := xf * Vector3(cos(t + off) * nail_r, sin(t + off) * nail_r, RIM_H + 0.0034)
			if k == 3 and off > 0.0:
				_tint = Callable()
				_sphere("matte", pos, 0.0035, BLACK, 6, Vector3(1, 1, 0.3), xf.basis)
				_tint = _old_brass
			elif k == 6 and off < 0.0:
				_tint = _rusty
				_sphere("iron", pos, 0.0065, IRON, 6, Vector3(1, 1, 0.5), xf.basis)
				_tint = _old_brass
			else:
				_sphere("old_brass", pos, 0.0062, BRASS, 6, Vector3(1, 1, 0.5), xf.basis)
	# grampo de ferro segurando uma emenda da frente que abriu, entre a cinta e a borda
	_tint = _rusty
	var gt := PI * 0.5 + TAU * 2.5 / SPOKES
	var gr := (RIM_IN + ch + BAND.x) * 0.5
	var gb := xf.basis * Basis(Vector3.BACK, gt + PI * 0.5)
	_box("iron", Vector3(0.05, 0.011, 0.003), Transform3D(gb, xf * Vector3(cos(gt) * gr, sin(gt) * gr, RIM_H + 0.0012)), IRON)
	for off in [-0.07, 0.07]:
		_sphere("iron", xf * Vector3(cos(gt + off) * gr, sin(gt + off) * gr, RIM_H + 0.003), 0.0042, IRON, 6, Vector3(1, 1, 0.5), xf.basis)

	# raios e punhos torneados, grossos
	var spoke := [Vector2(0, 0.05), Vector2(0.024, 0.05), Vector2(0.024, 0.112), Vector2(0.03, 0.118),
			Vector2(0.032, 0.127), Vector2(0.029, 0.137), Vector2(0.023, 0.15), Vector2(0.02, 0.185),
			Vector2(0.0215, 0.212), Vector2(0.027, 0.232), Vector2(0.027, 0.244), Vector2(0.023, 0.254),
			Vector2(0.023, 0.3), Vector2(0, 0.3)]
	var handle := [Vector2(0, 0.32), Vector2(0.022, 0.32), Vector2(0.022, 0.347), Vector2(0.029, 0.353),
			Vector2(0.029, 0.368), Vector2(0.021, 0.378), Vector2(0.018, 0.394), Vector2(0.022, 0.418),
			Vector2(0.027, 0.437), Vector2(0.027, 0.452), Vector2(0.022, 0.465), Vector2(0.0155, 0.476),
			Vector2(0.016, 0.484), Vector2(0.025, 0.496), Vector2(0.029, 0.509), Vector2(0.026, 0.522),
			Vector2(0.015, 0.532), Vector2(0, 0.535)]
	for k in SPOKES:
		var t := PI * 0.5 + TAU * k / SPOKES
		var sxf := xf * Transform3D(_along(Vector3(cos(t), sin(t), 0.0)), Vector3.ZERO)
		_tint = Callable()
		_lathe("wheel", spoke, sxf, tone.call(0.85, 1.05), 14)
		var grip: Color = tone.call(0.9, 1.1)
		if k == 5:
			# punho quebrado: sobrou o toco, com a madeira clara da quebra e lascas
			var stub := handle.slice(0, 7)
			stub.append(Vector2(0.019, 0.402))
			_lathe("wheel", stub, sxf, grip, 14)
			_lathe("wood", [Vector2(0.019, 0.402), Vector2(0.01, 0.407), Vector2(0, 0.405)], sxf, WOOD_LIGHT * 1.2, 14)
			for sp in 3:
				var ang := TAU * sp / 3.0 + 0.5
				_sphere("wood", sxf * Vector3(cos(ang) * 0.01, 0.409, sin(ang) * 0.01), 1.0, WOOD_LIGHT * 1.1, 5,
						Vector3(0.0035, 0.014, 0.0035), sxf.basis * Basis(Vector3(sin(ang), 0.0, -cos(ang)), 0.3))
		else:
			_lathe("wheel", handle, sxf, grip, 14)
		if k == 0:
			# punho do rei: corda enrolada no pescoço do punho
			for turn in 3:
				var ring := []
				for s2 in 13:
					var a := TAU * s2 / 12.0
					ring.append(Vector3(cos(a) * 0.0215, 0.381 + turn * 0.0058, sin(a) * 0.0215))
				_sweep("rope", ring, 0.0034, ROPE.darkened(0.15), 6, true, sxf)

	# tabuleta com o nome do navio, embaixo do timão
	_box("wheel", Vector3(0.58, 0.11, 0.03), board, Color.WHITE * 0.75)
	_tint = _old_brass
	_box("old_brass", Vector3(0.52, 0.07, 0.004), board * Transform3D(Basis(), Vector3(0, 0, 0.016)), BRASS)
	_tint = _rusty
	for bx in [-0.275, 0.275]:
		_sphere("iron", board * Vector3(bx, 0, 0.016), 0.008, IRON, 6, Vector3(1, 1, 0.5), base.basis)
	_tint = Callable()
	_label("MACACOS ME MORDAM", board * Vector3(0, -0.002, 0.0185), base.basis, 18, Color(0.18, 0.11, 0.05))
	_col_box(Vector3(1.1, 1.1, 0.26), base * Transform3D(Basis(), Vector3(0, 0, -0.04)))


## Madeira encardida: cada vértice um pouco mais claro ou mais escuro.
func _worn_wood(p: Vector3, col: Color) -> Color:
	var n := _noise.get_noise_3d(p.x * 300.0, p.y * 300.0, p.z * 300.0)
	return col * (0.86 + 0.28 * n)


## Latão velho, com manchas verdes de azinhavre.
func _old_brass(p: Vector3, col: Color) -> Color:
	var n := _noise.get_noise_3d(p.x * 500.0 + 40.0, p.y * 500.0, p.z * 500.0)
	return col.lerp(Color(0.36, 0.55, 0.45), smoothstep(-0.05, 0.3, n) * 0.85) * (0.85 + 0.2 * n)


## Ferro com manchas de ferrugem.
func _rusty(p: Vector3, col: Color) -> Color:
	var n := _noise.get_noise_3d(p.x * 400.0, p.y * 400.0 + 9.0, p.z * 400.0)
	return col.lerp(Color(0.45, 0.22, 0.1), smoothstep(-0.2, 0.25, n))


## Carranca de macaco entalhada em madeira e pintada de turquesa (modelo
## `monkey-figurehead.glb`), em cima de uma prateleira presa na parede por duas
## mãos-francesas. Olha para o meio da sala.
func _monkey_head(deg: float, y: float) -> void:
	const S := 0.27  # o modelo vem com ±1 m; fica com ~49 cm de altura
	const WALL := 2.975
	var wb := _wall(deg)
	var base := Transform3D(wb, _p(deg, WALL, y + 1.22))  # topo da prateleira, rente à parede
	var depth := 0.44
	# prateleira com a beirada da frente arredondada, presa em duas tábuas na parede
	_tint = _worn_wood
	_box("wood", Vector3(0.56, 0.04, depth), base * Transform3D(Basis(), Vector3(0, -0.02, depth * 0.5)), WOOD_DARK)
	_rod("wood", base * Vector3(-0.28, -0.02, depth), base * Vector3(0.28, -0.02, depth), 0.02, WOOD_DARK, 8)
	for bx in [-0.19, 0.19]:
		_box("wood", Vector3(0.045, 0.3, 0.03), base * Transform3D(Basis(), Vector3(bx, -0.19, 0.015)), WOOD)
		var a: Vector3 = base * Vector3(bx, -0.31, 0.03)
		var b: Vector3 = base * Vector3(bx, -0.045, depth - 0.07)
		var along := (b - a).normalized()
		var side := wb.x
		_box("wood", Vector3(0.035, a.distance_to(b), 0.035), Transform3D(Basis(side, along, side.cross(along)), (a + b) * 0.5), WOOD)
	_tint = _rusty
	for bx in [-0.19, 0.19]:
		for by in [-0.08, -0.29]:
			_sphere("iron", base * Vector3(bx, by, 0.031), 0.009, IRON, 6, Vector3(1, 1, 0.45), wb)
	_tint = Callable()

	# a cabeça, com a nuca a 2 cm da parede e o pescoço apoiado na tábua
	var scene: Node = MonkeyScene.instantiate()
	var src: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var aabb := src.mesh.get_aabb()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = (src.mesh.surface_get_material(0) as StandardMaterial3D).albedo_texture
	mat.roughness = 0.82  # madeira pintada e gasta: o material do modelo vinha metálico
	var head := MeshInstance3D.new()
	head.name = "Carranca"
	head.mesh = src.mesh
	head.material_override = mat
	head.transform = base * Transform3D(Basis().scaled(Vector3.ONE * S),
			Vector3(0, -aabb.position.y * S - 0.003, 0.02 - aabb.position.z * S))
	add_child(head)
	scene.free()
	# a Claire bate na prateleira e na cabeça (do pé das mãos-francesas ao cocuruto)
	var top := aabb.size.y * S
	var front := maxf(depth + 0.02, 0.02 + aabb.size.z * S)
	_col_box(Vector3(0.6, top + 0.33, front), base * Transform3D(Basis(), Vector3(0, (top - 0.33) * 0.5, front * 0.5)))


func _message_bottle(pos: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, PI * 0.5)
	var o := pos + Vector3.UP * 0.036
	_lathe("glass", BOTTLE, Transform3D(b, o), Color(0.75, 0.86, 0.82, 0.32), 12)
	_lathe("matte", [Vector2(0, 0.03), Vector2(0.017, 0.03), Vector2(0.017, 0.16), Vector2(0, 0.16)],
			Transform3D(b, o), PAPER, 8)
	_lathe("wood", [Vector2(0, 0.27), Vector2(0.013, 0.27), Vector2(0.015, 0.3), Vector2(0, 0.3)],
			Transform3D(b, o), WOOD_LIGHT, 8)


# ---------------------------------------------------------------- 1º andar

func _cabin(y: float) -> void:
	_hammock(y)
	_desk(138.0, y)
	_chest(Transform3D(_wall(100.0), _p(100.0, 2.45, y)), 0.7, 0.42, 0.3, 0.12, 0.0, WOOD)
	_col_box(Vector3(0.7, 0.45, 0.42), Transform3D(_wall(100.0), _p(100.0, 2.45, y + 0.22)))
	_perch(165.0, 2.1, y)
	_boots(_p(212.0, 1.45, y))
	_bottle(_p(322.0, 1.3, y), false, 0.0, 1)
	_bottle(_p(336.0, 1.05, y + 0.022), true, 1.2, 0)
	_bottle(_p(60.0, 1.5, y), false, 0.0, 0)


func _hammock(y: float) -> void:
	# Rede listrada pendurada no teto, atravessando o meio do andar.
	var axis := _rad(70.0)
	var side := Vector3.UP.cross(axis)
	var half := 1.15
	var shape := func(u: float, v: float) -> Vector3:
		var s := sin(PI * u)
		var along := (u - 0.5) * half * 2.0
		var height := 1.02 - 0.45 * pow(s, 0.9) + 0.12 * v * v * s
		return axis * along + side * v * 0.42 * pow(s, 0.5) + Vector3.UP * (y + height)
	var st := _s("cloth")
	var nu := 18
	var nv := 8
	var grid := []
	for i in nu + 1:
		var row := []
		for j in nv + 1:
			var u := float(i) / nu
			var v := lerpf(-1.0, 1.0, float(j) / nv)
			var p: Vector3 = shape.call(u, v)
			var du: Vector3 = shape.call(minf(u + 0.01, 1.0), v) - shape.call(maxf(u - 0.01, 0.0), v)
			var dv: Vector3 = shape.call(u, minf(v + 0.02, 1.0)) - shape.call(u, maxf(v - 0.02, -1.0))
			var n := dv.cross(du)
			n = n.normalized() if n.length_squared() > 1e-10 else Vector3.UP
			if n.y < 0.0:
				n = -n
			row.append([p, n])
		grid.append(row)
	for i in nu:
		for j in nv:
			var stripe := int(floor((float(j) + 0.5) / nv * 7.0)) % 2 == 0
			var col := Color(0.86, 0.8, 0.66) if stripe else Color(0.62, 0.16, 0.12)
			var q := [grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]]
			_quad(st, [q[0][0], q[1][0], q[2][0], q[3][0]], [q[0][1], q[1][1], q[2][1], q[3][1]], col)
	# argolas, cordinhas abrindo a rede e as cordas até os ganchos do teto
	for e in [-1.0, 1.0]:
		var ring_c: Vector3 = axis * half * e + Vector3.UP * (y + 1.04)
		var ring := []
		for k in 13:
			var t := TAU * k / 12.0
			ring.append(ring_c + (Vector3.UP * cos(t) + axis * sin(t)) * 0.035)
		_sweep("iron", ring, 0.007, IRON, 5, true)
		var u_edge := 0.07 if e < 0.0 else 0.93
		for v in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			_rod("rope", ring_c, shape.call(u_edge, v), 0.004, ROPE)
		var hook: Vector3 = axis * 1.55 * e + Vector3.UP * (y + _fh - 0.25)
		_rod("rope", ring_c + Vector3.UP * 0.035, hook, 0.012, ROPE)
		_rod("iron", hook, hook + Vector3.UP * 0.05, 0.012, IRON)
	_col_box(Vector3(0.65, 0.3, 1.7), Transform3D(Basis(Vector3.UP, atan2(axis.x, axis.z)), Vector3(0, y + 0.68, 0)))
	# o chapéu do capitão largado na rede
	var hat_at: Vector3 = shape.call(0.6, 0.1)
	_tricorn(Transform3D(Basis(Vector3.UP, 0.6) * Basis(Vector3.RIGHT, 0.15), hat_at + Vector3.UP * 0.01))


func _desk(deg: float, y: float) -> void:
	var xf := Transform3D(_wall(deg), _p(deg, 2.42, y))
	_box("wood", Vector3(1.0, 0.04, 0.5), xf * Transform3D(Basis(), Vector3(0, 0.72, 0)), WOOD)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box("wood", Vector3(0.05, 0.7, 0.05), xf * Transform3D(Basis(), Vector3(sx * 0.45, 0.35, sz * 0.2)), WOOD_DARK)
	_box("wood", Vector3(0.42, 0.12, 0.03), xf * Transform3D(Basis(), Vector3(0.22, 0.63, 0.24)), WOOD_DARK)
	_sphere("gold", xf * Vector3(0.22, 0.63, 0.262), 0.012, BRASS, 6)
	_col_box(Vector3(1.0, 0.74, 0.5), xf * Transform3D(Basis(), Vector3(0, 0.37, 0)))
	var top := 0.74
	# diário de bordo aberto
	for s in [-1.0, 1.0]:
		var cover := xf * Transform3D(Basis(Vector3.BACK, -s * 0.07), Vector3(-0.2 + s * 0.085, top + 0.008, 0.05))
		_box("leather", Vector3(0.18, 0.008, 0.25), cover, LEATHER)
		_box("matte", Vector3(0.16, 0.018, 0.23), cover * Transform3D(Basis(), Vector3(0, 0.012, 0)), PAPER)
	# tinteiro e pena
	var ink := xf * Vector3(0.04, top, 0.16)
	_lathe("glass", [Vector2(0, 0), Vector2(0.03, 0), Vector2(0.032, 0.03), Vector2(0.015, 0.045),
			Vector2(0.015, 0.055), Vector2(0, 0.055)], Transform3D(xf.basis, ink), Color(0.05, 0.05, 0.12, 0.92), 10)
	var q0 := ink + Vector3.UP * 0.03
	var q1 := q0 + xf.basis * Vector3(0.08, 0.24, -0.06)
	_rod("matte", q0, q1, 0.003, Color(0.85, 0.82, 0.75))
	var qd := (q1 - q0).normalized()
	_sphere("matte", q0.lerp(q1, 0.68), 1.0, Color(0.96, 0.95, 0.92), 8, Vector3(0.024, 0.085, 0.004),
			_along(qd) * Basis(Vector3.UP, 0.6))
	# luneta de latão
	var tel := Transform3D(xf.basis * Basis(Vector3.UP, 0.25) * Basis(Vector3.BACK, -PI * 0.5), xf * Vector3(0.02, top + 0.031, -0.14))
	_lathe("gold", [Vector2(0, 0), Vector2(0.03, 0), Vector2(0.03, 0.18), Vector2(0.026, 0.18), Vector2(0.026, 0.33),
			Vector2(0.022, 0.33), Vector2(0.022, 0.46), Vector2(0.024, 0.47), Vector2(0.024, 0.48), Vector2(0, 0.48)], tel, BRASS, 12)
	_lathe("leather", [Vector2(0.031, 0.03), Vector2(0.031, 0.15)], tel, LEATHER, 12)
	# navio na garrafa, num suporte de madeira
	_ship_bottle(xf * Transform3D(Basis(), Vector3(0.3, top, 0.1)))
	# vela num castiçal de latão
	var cs := xf * Vector3(-0.42, top, -0.16)
	_lathe("gold", [Vector2(0, 0), Vector2(0.05, 0), Vector2(0.05, 0.008), Vector2(0.044, 0.012),
			Vector2(0.012, 0.012), Vector2(0.012, 0.03), Vector2(0, 0.03)], Transform3D(Basis(), cs), BRASS, 14)
	_candle(cs + Vector3.UP * 0.03, false)
	# banquinho
	_barrel(Transform3D(Basis(), _p(deg, 1.75, y)), 0.44, 0.17, 0.19, WOOD)
	_col_cyl(0.19, 0.44, _p(deg, 1.75, y))
	# mapa preso na parede com um punhal
	var map := _map_texture(57, Vector2(70, 58), Vector2(98, 66))
	_wall_panel(map, deg, 2.975, y + 1.08, 0.42, 0.315, 0.0, false)
	var a := deg - rad_to_deg(0.17 / 2.97)
	var tip := _p(a, 3.03, y + 1.2)
	var base := _p(a, 2.86, y + 1.24)
	var bd := (base - tip).normalized()
	var blade_basis := Basis(Vector3.UP.cross(bd).normalized(), Vector3.UP, bd).orthonormalized()
	_box("iron", Vector3(0.005, 0.028, 0.17), Transform3D(blade_basis, (tip + base) * 0.5), Color(0.62, 0.63, 0.66))
	_box("gold", Vector3(0.085, 0.014, 0.014), Transform3D(blade_basis, base), BRASS)
	_rod("leather", base, base + bd * 0.09, 0.011, LEATHER)
	_sphere("gold", base + bd * 0.1, 0.016, BRASS, 8)


func _ship_bottle(xf: Transform3D) -> void:
	for x in [-0.09, 0.09]:
		_box("wood", Vector3(0.03, 0.035, 0.09), xf * Transform3D(Basis(), Vector3(x, 0.0175, 0)), WOOD_DARK)
	var r := 0.045
	var b := xf.basis * Basis(Vector3.BACK, PI * 0.5)
	var o := xf * Vector3(0.16, 0.03 + r, 0)
	var prof := []
	for p in BOTTLE:
		prof.append(p * Vector2(1.25, 1.2))
	_lathe("glass", prof, Transform3D(b, o), Color(0.74, 0.86, 0.84, 0.28), 14)
	# o navio lá dentro: casco, convés, dois mastros e as velas
	var c := xf * Vector3(0.0, 0.03 + r - 0.022, 0)
	_sphere("wood", c, 1.0, WOOD_DARK, 10, Vector3(0.1, 0.022, 0.03), xf.basis)
	_box("wood", Vector3(0.17, 0.004, 0.04), xf * Transform3D(Basis(), Vector3(0, 0.03 + r - 0.012, 0)), WOOD_LIGHT)
	for mx in [-0.035, 0.035]:
		var m0 := xf * Vector3(mx, 0.03 + r - 0.012, 0)
		_rod("wood", m0, m0 + xf.basis * Vector3(0, 0.06, 0), 0.0025, WOOD_DARK)
		_box("cloth", Vector3(0.002, 0.035, 0.045), xf * Transform3D(Basis(), Vector3(mx, 0.03 + r + 0.022, 0)), Color(0.95, 0.93, 0.86))
	_box("cloth", Vector3(0.002, 0.012, 0.018), xf * Transform3D(Basis(), Vector3(0.035, 0.03 + r + 0.052, 0)), BLACK)


func _perch(deg: float, r: float, y: float) -> void:
	var base := _p(deg, r, y)
	var t := _tan(deg)
	_lathe("wood", [Vector2(0, 0), Vector2(0.16, 0), Vector2(0.16, 0.03), Vector2(0.09, 0.05), Vector2(0, 0.05)],
			Transform3D(Basis(), base), WOOD_DARK, 16)
	_rod("wood", base, base + Vector3.UP * 1.02, 0.02, WOOD)
	var bar := base + Vector3.UP * 1.02
	_rod("wood", bar - t * 0.24, bar + t * 0.24, 0.016, WOOD)
	_lathe("matte", [Vector2(0, -0.04), Vector2(0.035, -0.04), Vector2(0.04, 0.0), Vector2(0.035, 0.0), Vector2(0, -0.035)],
			Transform3D(Basis(), bar + t * 0.2), Color(0.66, 0.36, 0.2), 10)
	_col_cyl(0.12, 1.05, base)
	_build_parrot(bar + Vector3.UP * 0.016, deg)


func _boots(pos: Vector3) -> void:
	var shaft := [Vector2(0, 0.0), Vector2(0.052, 0.0), Vector2(0.055, 0.25), Vector2(0.064, 0.3), Vector2(0.058, 0.3),
			Vector2(0.048, 0.26), Vector2(0, 0.26)]
	# uma em pé...
	var b1 := Transform3D(Basis(Vector3.UP, 0.9), pos)
	_lathe("leather", shaft, b1, BLACK, 12)
	_sphere("leather", b1 * Vector3(0, 0.035, -0.07), 1.0, BLACK, 10, Vector3(0.05, 0.04, 0.12), b1.basis)
	# ...e outra caída de lado
	var p2 := pos + Vector3(0.25, 0.06, 0.12)
	var b2 := Transform3D(Basis(Vector3.UP, 2.3) * Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.UP, PI), p2)
	_lathe("leather", shaft, b2, BLACK, 12)
	_sphere("leather", b2 * Vector3(0, 0.035, -0.07), 1.0, BLACK, 10, Vector3(0.05, 0.04, 0.12), b2.basis)


func _tricorn(xf: Transform3D) -> void:
	_lathe("leather", [Vector2(0, 0), Vector2(0.088, 0), Vector2(0.09, 0.05), Vector2(0.076, 0.085),
			Vector2(0.04, 0.1), Vector2(0, 0.102)], xf, BLACK, 16)
	var st := _s("cloth")
	var nt := 36
	var ns := 4
	var pt := func(t: float, s: float) -> Vector3:
		var k := 0.5 - 0.5 * cos(3.0 * t)   # 0 nas três pontas, 1 entre elas
		var rad := lerpf(0.085, lerpf(0.21, 0.165, k), s)
		var up := s * s * lerpf(0.02, 0.1, k)
		return xf * Vector3(cos(t) * rad, 0.012 + up, sin(t) * rad)
	var trim := []
	for i in nt:
		var t0 := TAU * i / nt
		var t1 := TAU * (i + 1) / nt
		for j in ns:
			var s0 := float(j) / ns
			var s1 := float(j + 1) / ns
			var v: Array = [pt.call(t0, s0), pt.call(t1, s0), pt.call(t1, s1), pt.call(t0, s1)]
			var n: Vector3 = (v[1] - v[0]).cross(v[3] - v[0]).normalized()
			if n.dot(xf.basis.y) < 0.0:
				n = -n
			_quad(st, v, [n, n, n, n], BLACK)
		trim.append(pt.call(t0, 1.0))
	_sweep("gold", trim, 0.005, GOLD, 5, true)


# ---------------------------------------------------------------- 2º andar

func _armory(y: float) -> void:
	_treasure(125.0, y)
	_cannon(295.0, y + 0.022)
	_balls(_p(250.0, 1.0, y + 0.022), 3)
	_col_box(Vector3(0.45, 0.35, 0.45), Transform3D(_wall(250.0), _p(250.0, 1.0, y + 0.17)))
	for deg in [82.0, 95.0]:
		var at := _p(deg, 2.5, y)
		_barrel(Transform3D(Basis(Vector3.UP, deg), at), 0.45, 0.16, 0.185, Color(0.26, 0.17, 0.11))
		_col_cyl(0.19, 0.45, at)
		_label("XXX", at - _rad(deg) * 0.188 + Vector3.UP * 0.24, _wall(deg), 22, Color(0.85, 0.82, 0.7))
	_weapons_barrel(152.0, y)
	_net(y)
	_bottle(_p(30.0, 1.35, y), false, 0.0, 1)
	_bottle(_p(45.0, 1.2, y), true, 0.3, 0)


func _treasure(deg: float, y: float) -> void:
	var w := 0.8
	var d := 0.46
	var h := 0.36
	var xf := Transform3D(_wall(deg), _p(deg, 2.4, y))
	_chest(xf, w, d, h, 0.14, deg_to_rad(105.0), Color(0.42, 0.24, 0.12))
	_col_box(Vector3(w, h + 0.1, d), xf * Transform3D(Basis(), Vector3(0, (h + 0.1) * 0.5, 0)))
	# o monte de ouro, com moedas por cima e caindo na frente
	var pc := Vector3(0, h - 0.02, 0)
	var pr := Vector3(w * 0.5 - 0.035, 0.12, d * 0.5 - 0.035)
	_sphere("gold", xf * pc, 1.0, GOLD, 18, pr, xf.basis)
	for i in 40:
		var a := _rng.randf() * TAU
		var k := sqrt(_rng.randf()) * 0.92
		var lx := cos(a) * k * pr.x
		var lz := sin(a) * k * pr.z
		var ly := pr.y * sqrt(maxf(0.0, 1.0 - k * k))
		var n := Vector3(lx / (pr.x * pr.x), ly / (pr.y * pr.y), lz / (pr.z * pr.z)).normalized()
		_coin(xf * (pc + Vector3(lx, ly, lz)), xf.basis * _along(n) * Basis(Vector3.UP, _rng.randf() * TAU))
	for i in 14:
		var local := Vector3(_rng.randf_range(-0.5, 0.45), 0.0, d * 0.5 + _rng.randf_range(0.03, 0.4))
		var tilt := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(-0.2, 0.2))
		if i < 3:
			# umas em pé, rolando
			tilt = Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5)
			local.y = 0.019
		_coin(xf * local, xf.basis * tilt)
	# pedras preciosas no monte
	var gems := [Color(0.75, 0.04, 0.1), Color(0.05, 0.6, 0.25), Color(0.1, 0.22, 0.85), Color(0.75, 0.04, 0.1), Color(0.55, 0.1, 0.7)]
	for i in gems.size():
		var a := TAU * i / gems.size() + 0.4
		var k := 0.45 + 0.2 * (i % 2)
		var lx := cos(a) * k * pr.x
		var lz := sin(a) * k * pr.z
		var ly := pr.y * sqrt(maxf(0.0, 1.0 - k * k))
		_sphere("gem", xf * (pc + Vector3(lx, ly + 0.01, lz)), 0.022, gems[i], 6, Vector3.ONE, Basis(Vector3.UP, a))
	# colar de pérolas pendurado na borda da frente
	var pearls := []
	for i in 40:
		var s := i / 39.0
		pearls.append(Vector3(lerpf(-0.22, 0.14, s), h + 0.012 - 0.19 * sin(PI * s), d * 0.5 + 0.014))
	for i in pearls.size():
		_sphere("gem", xf * (pearls[i] as Vector3), 0.0095, Color(0.96, 0.94, 0.88), 8)
	# taça de ouro ao lado
	_lathe("gold", GOBLET, Transform3D(Basis(), xf * Vector3(w * 0.5 + 0.12, 0, 0.12)), GOLD, 14)


func _cannon(deg: float, y: float) -> void:
	# A boca aponta para a janelinha da escada; a traseira fica no meio do andar.
	var xf := Transform3D(_wall(deg), _p(deg, 0.6, y))
	for sx in [-1.0, 1.0]:
		_box("wood", Vector3(0.07, 0.22, 0.9), xf * Transform3D(Basis(), Vector3(sx * 0.2, 0.21, 0.0)), WOOD_DARK)
		_box("wood", Vector3(0.07, 0.12, 0.45), xf * Transform3D(Basis(), Vector3(sx * 0.2, 0.37, 0.2)), WOOD_DARK)
	_box("wood", Vector3(0.33, 0.12, 0.08), xf * Transform3D(Basis(), Vector3(0, 0.22, -0.38)), WOOD_DARK)
	for z in [-0.3, 0.3]:
		_rod("iron", xf * Vector3(-0.3, 0.1, z), xf * Vector3(0.3, 0.1, z), 0.022, IRON)
		for sx in [-1.0, 1.0]:
			var wb := xf.basis * Basis(Vector3.BACK, -PI * 0.5)
			var wc := xf * Vector3(sx * 0.27 - 0.025, 0.1, z)
			_lathe("wood", [Vector2(0, 0), Vector2(0.1, 0), Vector2(0.1, 0.05), Vector2(0, 0.05)], Transform3D(wb, wc), WOOD, 14)
			_lathe("iron", [Vector2(0.101, 0.004), Vector2(0.101, 0.046)], Transform3D(wb, wc), IRON, 14)
	var bb := xf.basis * Basis(Vector3.RIGHT, -PI * 0.5 + 0.07)
	var bo := xf * Vector3(0, 0.43, 0.36)
	_lathe("iron", [Vector2(0, -0.085), Vector2(0.03, -0.08), Vector2(0.038, -0.06), Vector2(0.02, -0.035),
			Vector2(0.09, -0.012), Vector2(0.13, 0.0), Vector2(0.13, 0.05), Vector2(0.12, 0.06),
			Vector2(0.118, 0.36), Vector2(0.108, 0.37), Vector2(0.106, 0.72), Vector2(0.097, 0.73),
			Vector2(0.092, 0.98), Vector2(0.108, 1.0), Vector2(0.114, 1.06), Vector2(0.1, 1.1),
			Vector2(0.05, 1.1), Vector2(0.05, 1.0), Vector2(0, 1.0)], Transform3D(bb, bo), Color(0.14, 0.14, 0.15), 18)
	_rod("iron", xf * Vector3(-0.2, 0.43, -0.08), xf * Vector3(0.2, 0.43, -0.08), 0.03, IRON)
	_col_box(Vector3(0.62, 0.56, 1.25), xf * Transform3D(Basis(), Vector3(0, 0.28, -0.15)))
	# soquete encostado no canhão
	_rod("wood", xf * Vector3(0.34, 0.02, 0.45), xf * Vector3(0.36, 0.5, -0.9), 0.016, WOOD_LIGHT)
	_lathe("wood", [Vector2(0, 0), Vector2(0.05, 0), Vector2(0.05, 0.1), Vector2(0, 0.1)],
			Transform3D(_along((xf * Vector3(0.36, 0.5, -0.9)) - (xf * Vector3(0.34, 0.02, 0.45))), xf * Vector3(0.36, 0.5, -0.9)), WOOD_DARK, 10)


func _weapons_barrel(deg: float, y: float) -> void:
	var at := _p(deg, 2.45, y)
	_barrel(Transform3D(Basis(), at), 0.72, 0.23, 0.25, WOOD, true)
	_col_cyl(0.26, 0.72, at)
	var inward := -_rad(deg)
	# dois remos de pá para cima, encostados para o lado da sala
	for i in 2:
		var off := _tan(deg) * (0.08 if i == 0 else -0.07)
		var foot := at + off + Vector3.UP * 0.1
		var dir := (Vector3.UP * cos(0.32) + inward * sin(0.32) + _tan(deg) * (0.08 if i == 0 else -0.1)).normalized()
		var top := foot + dir * 1.35
		_rod("wood", foot, top, 0.018, WOOD_LIGHT)
		var bl := _along(dir) * Basis(Vector3.UP, 0.4 + i)
		_box("wood", Vector3(0.14, 0.4, 0.016), Transform3D(bl, top - dir * 0.18), WOOD_LIGHT)
	# três sabres de cabo para cima
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		var foot := at + Vector3(cos(a), 0.0, sin(a)) * 0.11 + Vector3.UP * 0.35
		var dir := (Vector3.UP + Vector3(cos(a), 0.0, sin(a)) * 0.22).normalized()
		var guard := foot + dir * 0.45
		var b := _along(dir) * Basis(Vector3.UP, a)
		_box("iron", Vector3(0.035, 0.45, 0.006), Transform3D(b, foot + dir * 0.225), Color(0.62, 0.63, 0.66))
		_box("gold", Vector3(0.09, 0.014, 0.02), Transform3D(b, guard), BRASS)
		_rod("leather", guard, guard + dir * 0.11, 0.012, LEATHER)
		_sphere("gold", guard + dir * 0.125, 0.017, BRASS, 8)
		# arco do punho, da guarda até o pomo
		var bow := []
		for k in 7:
			var t := k / 6.0
			bow.append(guard + b * Vector3(0.045 + 0.02 * sin(PI * t) - 0.03 * t, 0.115 * t, 0.0))
		_sweep("gold", bow, 0.004, BRASS, 5)


func _net(y: float) -> void:
	# Rede de pesca jogada por cima do guarda-corpo do vão, caindo para a escada.
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for py in 32:
		for px in 32:
			var a := fposmod((px + py) / 8.0, 1.0)
			var b := fposmod((px - py) / 8.0, 1.0)
			var on := minf(minf(a, 1.0 - a), minf(b, 1.0 - b)) < 0.09
			img.set_pixel(px, py, Color(0.6, 0.5, 0.33, 1.0) if on else Color(0, 0, 0, 0))
	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.45
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.95
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu := 14
	var nv := 16
	var rail := 1.67
	var pt := func(u: float, v: float) -> Vector3:
		var a := deg_to_rad(lerpf(205.0, 238.0, u))
		var r := lerpf(1.22, 1.95, v)
		var hy := 1.03
		if r < rail:
			hy -= 5.4 * pow(rail - r, 2.0) + 0.03 * sin(u * 9.0)
		else:
			hy -= 4.5 * pow(r - rail, 1.6) * (1.0 + 0.25 * sin(u * 11.0))
		return Vector3(cos(a) * r, y + maxf(hy, 0.02 if r < rail else -1.0), sin(a) * r)
	for i in nu:
		for j in nv:
			var u0 := float(i) / nu
			var u1 := float(i + 1) / nu
			var v0 := float(j) / nv
			var v1 := float(j + 1) / nv
			var v: Array = [pt.call(u0, v0), pt.call(u1, v0), pt.call(u1, v1), pt.call(u0, v1)]
			var n: Vector3 = (v[1] - v[0]).cross(v[3] - v[0]).normalized()
			if n.y < 0.0:
				n = -n
			var uv := [Vector2(u0 * 7.0, v0 * 7.0), Vector2(u1 * 7.0, v0 * 7.0), Vector2(u1 * 7.0, v1 * 7.0), Vector2(u0 * 7.0, v1 * 7.0)]
			_tri_uv(st, [v[0], v[1], v[2]], [uv[0], uv[1], uv[2]], n)
			_tri_uv(st, [v[0], v[2], v[3]], [uv[0], uv[2], uv[3]], n)
	var mi := MeshInstance3D.new()
	mi.name = "RedeDePesca"
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)
	# boias de vidro presas na rede
	var floats := [[0.3, 0.12], [0.62, 0.3], [0.8, 0.08]]
	for f in floats:
		var p: Vector3 = pt.call(f[0], f[1])
		_sphere("glass", p + Vector3.UP * 0.07, 0.07, Color(0.2, 0.55, 0.38, 0.55), 12)
	_sphere("glass", _p(232.0, 1.15, y + 0.06), 0.06, Color(0.25, 0.45, 0.55, 0.55), 12)


# ---------------------------------------------------------------- escada

func _stair_bottles() -> void:
	# Garrafas esquecidas nos degraus, coladas na parede.
	var rise := _fh / _steps
	for e in [[0, 5, false], [1, 13, true], [2, 2, false], [0, 18, true]]:
		var f: int = e[0]
		var s: int = e[1]
		var deg := (s + 0.5) * 360.0 / _steps
		var top := f * _fh + (s + 0.5) * rise
		_bottle(_p(deg, 2.83, top), e[2], deg_to_rad(deg) + 1.4, s % 2)


# ---------------------------------------------------------------- peças

## Garrafa vazia com a base em pos (deitada: encostada no chão pela barriga).
func _bottle(pos: Vector3, lying := false, yaw := 0.0, kind := -1, cork := false) -> void:
	var grog := kind == 1 or (kind < 0 and _rng.randf() < 0.4)
	var prof: Array = GROG if grog else BOTTLE
	var col: Color = GLASS_COLORS[_rng.randi() % GLASS_COLORS.size()]
	var b := Basis(Vector3.UP, yaw)
	var o := pos
	if lying:
		b = b * Basis(Vector3.BACK, PI * 0.5)
		o = pos + Vector3.UP * (prof[3] as Vector2).x
	_lathe("glass", prof, Transform3D(b, o), col, 12)
	if cork:
		var top: float = (prof[prof.size() - 1] as Vector2).y
		_lathe("wood", [Vector2(0, -0.012), Vector2(0.011, -0.012), Vector2(0.012, 0.012), Vector2(0, 0.012)],
				Transform3D(b, o + b.y * top), WOOD_LIGHT, 8)


func _candle(pos: Vector3, lit_room: bool) -> void:
	_lathe("matte", CANDLE, Transform3D(Basis(), pos), WAX, 10)
	# pingos de cera escorrendo
	for i in 4:
		var a := _rng.randf() * TAU
		var d := Vector3(cos(a), 0.0, sin(a))
		var h := _rng.randf_range(-0.05, 0.03)
		_sphere("matte", pos + d * 0.013 + Vector3.UP * h, 1.0, WAX, 6, Vector3(0.006, 0.02, 0.006))
	_rod("matte", pos + Vector3.UP * 0.095, pos + Vector3.UP * 0.108, 0.0015, BLACK)
	_lathe("flame", FLAME, Transform3D(Basis(), pos + Vector3.UP * 0.1), Color(1.0, 0.78, 0.35), 8)
	if lit_room:
		_candle_light = OmniLight3D.new()
		_candle_light.light_color = Color(1.0, 0.7, 0.36)
		_candle_light.omni_range = 3.2
		_candle_light.light_energy = 0.9
		_candle_light.position = pos + Vector3.UP * 0.13
		add_child(_candle_light)


func _tankard(pos: Vector3, yaw: float) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), pos)
	_lathe("iron", TANKARD, xf, PEWTER, 14)
	var pts := []
	for k in 8:
		var t := PI * k / 7.0
		pts.append(Vector3(0.04 + sin(t) * 0.035, 0.065 + cos(t) * 0.035, 0))
	_sweep("iron", pts, 0.006, PEWTER, 5, false, xf)


func _coin(pos: Vector3, b: Basis) -> void:
	_lathe("gold", COIN, Transform3D(b, pos), GOLD.lerp(Color(0.85, 0.6, 0.25), _rng.randf() * 0.5), 10)


func _dice(pos: Vector3) -> void:
	for i in 2:
		var b := Basis(Vector3.UP, _rng.randf() * TAU)
		var c := pos + Vector3(i * 0.04, 0.011, i * 0.015)
		_box("matte", Vector3(0.022, 0.022, 0.022), Transform3D(b, c), Color(0.93, 0.91, 0.86))
		var pips := [Vector3.ZERO] if i == 0 else [Vector3(-0.006, 0, -0.006), Vector3.ZERO, Vector3(0.006, 0, 0.006)]
		for p in pips:
			_sphere("matte", c + b * (p as Vector3) + Vector3.UP * 0.011, 0.0028, BLACK, 6)


func _cards(pos: Vector3) -> void:
	for i in 4:
		var b := Basis(Vector3.UP, 0.3 + i * 0.28)
		_box("matte", Vector3(0.056, 0.002, 0.085), Transform3D(b, pos + Vector3.UP * (0.001 + i * 0.002) + b * Vector3(0, 0, -0.02)),
				Color(0.95, 0.94, 0.9))
		_box("matte", Vector3(0.012, 0.0004, 0.012), Transform3D(b, pos + Vector3.UP * (0.0022 + i * 0.002) + b * Vector3(0, 0, -0.035)),
				Color(0.7, 0.08, 0.06) if i % 2 == 0 else BLACK)


func _compass(pos: Vector3) -> void:
	_lathe("gold", [Vector2(0, 0), Vector2(0.035, 0), Vector2(0.035, 0.012), Vector2(0.03, 0.014), Vector2(0, 0.014)],
			Transform3D(Basis(), pos), BRASS, 16)
	_lathe("matte", [Vector2(0.029, 0.0), Vector2(0, 0.0)], Transform3D(Basis(), pos + Vector3.UP * 0.0145), PAPER, 16)
	var b := Basis(Vector3.UP, 0.7)
	_box("matte", Vector3(0.004, 0.002, 0.026), Transform3D(b, pos + Vector3.UP * 0.0157 + b * Vector3(0, 0, -0.012)), Color(0.75, 0.08, 0.05))
	_box("matte", Vector3(0.004, 0.002, 0.026), Transform3D(b, pos + Vector3.UP * 0.0157 + b * Vector3(0, 0, 0.012)), BLACK)


func _balls(center: Vector3, rows: int) -> void:
	var rb := 0.075
	var cx := (rows - 1) * rb
	var cz := (rows - 1) / 3.0 * sqrt(3.0) * rb
	for k in rows:
		var side := rows - k
		for j in side:
			for i in side - j:
				var x := (i * 2.0 + j + k) * rb - cx
				var z := (j + k / 3.0) * sqrt(3.0) * rb - cz
				var yy := rb + k * rb * 2.0 * sqrt(2.0 / 3.0)
				_sphere("iron", center + Vector3(x, yy, z), rb, Color(0.13, 0.13, 0.14), 12)


func _rope_coil(center: Vector3, outer: float, turns: float) -> void:
	var pts := []
	var n := int(turns * 24.0)
	for i in n + 1:
		var t := float(i) / n
		var a := t * turns * TAU
		var r := lerpf(0.05, outer, t)
		pts.append(center + Vector3(cos(a) * r, 0.018 + 0.004 * sin(a * 0.5), sin(a) * r))
	# a ponta solta
	var last: Vector3 = pts[pts.size() - 1]
	var a_end := turns * TAU
	for k in range(1, 6):
		pts.append(last + Vector3(-sin(a_end), 0.0, cos(a_end)) * 0.06 * k + Vector3(cos(a_end), 0.0, sin(a_end)) * 0.01 * k * k)
	_sweep("rope", pts, 0.018, ROPE, 6)
	# uma segunda volta por cima
	var top := []
	for i in 49:
		var a := TAU * 1.6 * i / 48.0 + 0.5
		top.append(center + Vector3(cos(a) * outer * 0.7, 0.05, sin(a) * outer * 0.7))
	_sweep("rope", top, 0.018, ROPE.darkened(0.08), 6)


## Barril (ou barrilzinho) com aros de ferro; xf põe o centro do fundo e o eixo (Y).
func _barrel(xf: Transform3D, h: float, r0: float, r1: float, tint: Color, open := false) -> void:
	var prof := [Vector2(0, 0)]
	for k in 11:
		prof.append(Vector2(r0 + (r1 - r0) * sin(PI * k / 10.0), h * k / 10.0))
	if open:
		prof.append(Vector2(r0 - 0.018, h))
		prof.append(Vector2(r0 - 0.022, 0.12))
		prof.append(Vector2(0, 0.12))
	else:
		prof.append(Vector2(r0 - 0.012, h))
		prof.append(Vector2(r0 - 0.012, h - 0.015))
		prof.append(Vector2(0, h - 0.015))
	_lathe("wood", prof, xf, tint.darkened(_rng.randf() * 0.15), 18)
	for f in [0.07, 0.3, 0.7, 0.93]:
		var yy: float = h * f
		var r := r0 + (r1 - r0) * sin(PI * f) + 0.003
		var ring := []
		for k in 21:
			var t := TAU * k / 20.0
			ring.append(Vector3(cos(t) * r, yy, sin(t) * r))
		_sweep("iron", ring, 0.008, IRON, 4, true, xf)


## Baú com tampa abaulada; open_angle abre a tampa pela dobradiça de trás.
func _chest(xf: Transform3D, w: float, d: float, h: float, lid_h: float, open_angle: float, wood: Color) -> void:
	_box("wood", Vector3(w, h, d), xf * Transform3D(Basis(), Vector3(0, h * 0.5, 0)), wood)
	for sx in [-0.32, 0.32]:
		for sz in [-1.0, 1.0]:
			_box("iron", Vector3(0.04, h, 0.008), xf * Transform3D(Basis(), Vector3(sx * w, h * 0.5, sz * (d * 0.5 + 0.004))), IRON)
	var lid := xf * Transform3D(Basis(Vector3.RIGHT, -open_angle), Vector3(0, h, -d * 0.5))
	var st := _s("wood")
	var n := 10
	var arc := func(t: float, grow: float) -> Vector3:
		return Vector3(0, (lid_h + grow) * sin(t), d * 0.5 + (d * 0.5 + grow) * cos(t))
	for k in n:
		var t0 := PI * k / n
		var t1 := PI * (k + 1) / n
		var p0: Vector3 = arc.call(t0, 0.0)
		var p1: Vector3 = arc.call(t1, 0.0)
		var n0 := (lid.basis * Vector3(0, sin(t0) / lid_h, cos(t0) / (d * 0.5))).normalized()
		var n1 := (lid.basis * Vector3(0, sin(t1) / lid_h, cos(t1) / (d * 0.5))).normalized()
		var hx := Vector3(w * 0.5, 0, 0)
		_quad(st, [lid * (p0 - hx), lid * (p0 + hx), lid * (p1 + hx), lid * (p1 - hx)], [n0, n0, n1, n1], wood)
		for sx in [-1.0, 1.0]:
			var c := lid * Vector3(sx * w * 0.5, 0, d * 0.5)
			var nn := lid.basis * Vector3(sx, 0, 0)
			_tri(st, c, lid * (p0 + hx * sx), lid * (p1 + hx * sx), nn, nn, nn, wood)
	# lado de dentro da tampa
	var under := lid.basis * Vector3.DOWN
	_quad(st, [lid * Vector3(-w * 0.5, 0, 0), lid * Vector3(w * 0.5, 0, 0), lid * Vector3(w * 0.5, 0, d), lid * Vector3(-w * 0.5, 0, d)],
			[under, under, under, under], wood.darkened(0.3))
	# cintas de ferro na tampa, fechadura de latão
	for sx in [-0.32, 0.32]:
		var band := []
		for k in n + 1:
			band.append(Vector3(sx * w, 0, 0) + arc.call(PI * k / n, 0.004))
		_sweep("iron", band, 0.006, IRON, 4, false, lid)
	_box("gold", Vector3(0.07, 0.09, 0.012), xf * Transform3D(Basis(), Vector3(0, h - 0.04, d * 0.5 + 0.006)), BRASS)
	_box("matte", Vector3(0.012, 0.03, 0.004), xf * Transform3D(Basis(), Vector3(0, h - 0.045, d * 0.5 + 0.013)), BLACK)


# ---------------------------------------------------------------- papagaio

func _build_parrot(perch_top: Vector3, deg: float) -> void:
	var sp: Dictionary = {}
	for s in BirdSpecies.LIST:
		if str(s.name).begins_with("Arara"):
			sp = s
	if sp.is_empty():
		return
	var m: Dictionary = BirdMesh.build(sp)
	var pitch: float = sp.get("rest_pitch", 0.6)
	var hip: Vector3 = sp.legs.hip
	var stand: float = sp.legs.len - (hip.y * cos(pitch) - hip.z * sin(pitch))
	var node := Node3D.new()
	node.name = "Papagaio"
	node.position = perch_top + Vector3.UP * stand
	node.basis = Basis(Vector3.UP, PI * 0.5 - deg_to_rad(deg)) * Basis(Vector3.RIGHT, pitch)
	add_child(node)
	_mesh_child(node, m.body)
	_mesh_child(node, m.folded)
	var neck := Node3D.new()
	neck.position = sp.head.pivot
	node.add_child(neck)
	_mesh_child(neck, m.head)
	for side in [1.0, -1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(hip.x * side, hip.y, hip.z)
		leg.rotation.x = -pitch
		node.add_child(leg)
		_mesh_child(leg, m.leg)
	var voice := AudioStreamPlayer3D.new()
	voice.stream = AudioGen.macaw_call()
	voice.volume_db = -5.0
	voice.unit_size = 2.5
	voice.max_distance = 30.0
	node.add_child(voice)
	_parrot = {"node": node, "neck": neck, "voice": voice, "base": node.position,
		"want": Vector3.ZERO, "timer": 0.0, "call": 0.0, "near": false, "bob": 0.0}


func _mesh_child(parent: Node3D, mesh: Mesh) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	parent.add_child(mi)


## O papagaio olha em volta; com a Claire perto, segue ela com a cabeça e grita.
func _update_parrot(delta: float) -> void:
	if _parrot.is_empty():
		return
	var node: Node3D = _parrot.node
	var neck: Node3D = _parrot.neck
	var gb := node.global_basis
	var fwd := -gb.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	if (_parrot.want as Vector3) == Vector3.ZERO:
		_parrot.want = fwd
	var near := false
	if player and is_instance_valid(player):
		var to := player.global_position + Vector3.UP * 1.1 - neck.global_position
		if to.length() < 7.0 and fwd.dot(to.normalized()) > -0.35:
			near = true
			_parrot.want = to.normalized()
	if near and not _parrot.near:
		_parrot.call = 0.4
	_parrot.near = near
	_parrot.timer -= delta
	if not near and _parrot.timer <= 0.0:
		_parrot.timer = _rng.randf_range(1.2, 3.5)
		_parrot.want = (Basis(Vector3.UP, _rng.randf_range(-1.1, 1.1)) * fwd + Vector3.UP * _rng.randf_range(-0.25, 0.2)).normalized()
	if near:
		_parrot.call -= delta
		if _parrot.call <= 0.0:
			_parrot.call = _rng.randf_range(4.0, 9.0)
			_parrot.bob = 1.0
			(_parrot.voice as AudioStreamPlayer3D).play()
	var inv := gb.inverse()
	var want_local := inv * (_parrot.want as Vector3)
	var up_local := inv * Vector3.UP
	if want_local.cross(up_local).length_squared() > 1e-4:
		var target := Basis.looking_at(want_local, up_local)
		neck.basis = neck.basis.orthonormalized().slerp(target, 1.0 - exp(-7.0 * delta))
	_parrot.bob = maxf(0.0, _parrot.bob - delta * 1.2)
	node.position = (_parrot.base as Vector3) + Vector3.UP * 0.02 * absf(sin(_time * 16.0)) * _parrot.bob


# ---------------------------------------------------------------- texturas

func _image(w: int, h: int, px: Callable) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			img.set_pixel(x, y, px.call(Vector2(x + 0.5, y + 0.5)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _parchment(p: Vector2, size: Vector2) -> Color:
	var n := _noise.get_noise_2d(p.x * 2.0, p.y * 2.0)
	var col := Color(0.86, 0.76, 0.55) * (0.92 + 0.1 * n)
	var edge := minf(minf(p.x, p.y), minf(size.x - p.x, size.y - p.y))
	var burn := 1.0 - smoothstep(0.0, 8.0 + 5.0 * n, edge)
	col = col.lerp(Color(0.36, 0.22, 0.1), burn * 0.85)
	col.a = 1.0
	return col


static func _ink(col: Color, ink: Color, sdf: float) -> Color:
	return col.lerp(ink, clampf(0.5 - sdf, 0.0, 1.0))


static func _seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Mapa do tesouro: ilha, caminho pontilhado, o X e a rosa dos ventos.
func _map_texture(seed: int, island: Vector2, x_mark: Vector2) -> ImageTexture:
	var dots := []
	var a := Vector2(14, 108)
	var c1 := Vector2(50, 112)
	var c2 := Vector2(island.x - 30, island.y + 10)
	for k in 40:
		var t := k / 39.0
		var u := 1.0 - t
		var q := a * u * u * u + c1 * 3.0 * u * u * t + c2 * 3.0 * u * t * t + x_mark * t * t * t
		if dots.is_empty() or (dots[dots.size() - 1] as Vector2).distance_to(q) > 5.5:
			dots.append(q)
	var shape_noise := FastNoiseLite.new()
	shape_noise.seed = seed
	shape_noise.frequency = 0.9
	var px := func(p: Vector2) -> Color:
		var col := _parchment(p, Vector2(160, 120))
		var ink := Color(0.3, 0.19, 0.1)
		var ang := (p - island).angle()
		var d := p.distance_to(island) - (34.0 + 10.0 * shape_noise.get_noise_2d(cos(ang), sin(ang)))
		if d < 0.0:
			col = col.lerp(Color(0.78, 0.68, 0.44), 0.6)
		col = _ink(col, ink, absf(d) - 0.7)
		col = _ink(col, ink.lerp(col, 0.6), absf(d - 4.5) - 0.35)
		# montanhas
		for m in [Vector2(-12, 4), Vector2(-4, 8)]:
			var mc: Vector2 = island + m
			col = _ink(col, ink, minf(_seg(p, mc + Vector2(-5, 4), mc + Vector2(0, -4)), _seg(p, mc + Vector2(0, -4), mc + Vector2(5, 4))) - 0.5)
		for dp in dots:
			col = _ink(col, Color(0.6, 0.1, 0.05), p.distance_to(dp) - 1.4)
		var x := minf(_seg(p, x_mark + Vector2(-5, -5), x_mark + Vector2(5, 5)), _seg(p, x_mark + Vector2(-5, 5), x_mark + Vector2(5, -5)))
		col = _ink(col, Color(0.68, 0.07, 0.04), x - 1.3)
		var rose := Vector2(136, 22)
		col = _ink(col, ink, absf(p.distance_to(rose) - 9.0) - 0.4)
		col = _ink(col, ink, minf(_seg(p, rose + Vector2(0, -13), rose + Vector2(0, 13)), _seg(p, rose + Vector2(-13, 0), rose + Vector2(13, 0))) - 0.5)
		col = _ink(col, ink, (absf(p.x - rose.x) / 3.0 + absf(p.y - rose.y) / 11.0 - 1.0) * 2.5)
		return col
	return _image(160, 120, px)


# ---------------------------------------------------------------- geometria

func _make_materials() -> void:
	_mats.wood = Props.rough_material(Color.WHITE, Vector3(1.2, 4.0, 1.2), 1.1, 0.85)
	var iron := Props.rough_material(Color.WHITE, Vector3(3.0, 3.0, 3.0), 0.6, 0.5)
	iron.metallic = 0.55
	_mats.iron = iron
	var gold := StandardMaterial3D.new()
	gold.metallic = 1.0
	gold.roughness = 0.3
	gold.emission_enabled = true
	gold.emission = Color(0.4, 0.26, 0.05)
	gold.emission_energy_multiplier = 0.2
	_mats.gold = gold
	var old_brass := StandardMaterial3D.new()
	old_brass.metallic = 0.6
	old_brass.roughness = 0.5
	_mats.old_brass = old_brass
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.06
	glass.metallic_specular = 1.0
	_mats.glass = glass
	var cloth := Props.rough_material(Color.WHITE, Vector3(9.0, 9.0, 9.0), 0.5, 0.95)
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats.cloth = cloth
	_mats.rope = Props.rough_material(Color.WHITE, Vector3(14.0, 14.0, 14.0), 1.6, 0.95)
	_mats.leather = Props.material(Color.WHITE, 0.55)
	_mats.matte = Props.material(Color.WHITE, 0.7)
	var gem := StandardMaterial3D.new()
	gem.roughness = 0.05
	gem.metallic = 0.25
	gem.metallic_specular = 1.0
	_mats.gem = gem
	var flame := StandardMaterial3D.new()
	flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats.flame = flame
	_mats.fresh = Props.material(Color.WHITE, 0.75)
	for m in _mats.values():
		var sm := m as StandardMaterial3D
		sm.albedo_color = Color.WHITE
		sm.vertex_color_use_as_albedo = true
		sm.vertex_color_is_srgb = true
	for key in DUST_PASS:
		var dust := ShaderMaterial.new()
		dust.shader = DustShader
		dust.set_shader_parameter("amount", DUST_PASS[key])
		dust.render_priority = -1    # antes do vidro, para não cobrir as garrafas
		(_mats[key] as Material).next_pass = dust


func _s(key: String) -> SurfaceTool:
	if not _st.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[key] = st
		_dust_of[st] = DUST_VERTEX.get(key, 0.0)
	return _st[key]


func _p(deg: float, r: float, y: float) -> Vector3:
	var a := deg_to_rad(deg)
	return Vector3(cos(a) * r, y, sin(a) * r)


func _rad(deg: float) -> Vector3:
	return _p(deg, 1.0, 0.0)


func _tan(deg: float) -> Vector3:
	var a := deg_to_rad(deg)
	return Vector3(-sin(a), 0.0, cos(a))


## Base de quem fica encostado na parede no ângulo deg: X ao longo da parede, +Z para o meio.
func _wall(deg: float) -> Basis:
	return Basis(Vector3.UP, -deg_to_rad(deg) - PI * 0.5)


## Base com o Y apontando para d.
func _along(d: Vector3) -> Basis:
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD) if absf(y.z) < 0.9 else y.cross(Vector3.RIGHT)
	x = x.normalized()
	return Basis(x, y, x.cross(y))


## Triângulo com a frente para o lado das normais.
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, col: Color) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-16:
		return
	if n.dot(na + nb + nc) > 0.0:
		var t := b
		b = c
		c = t
		var tn := nb
		nb = nc
		nc = tn
	var tinted := _tint.is_valid()
	var dk: float = _dust_of.get(st, 0.0)
	st.set_color(_shade(a, na, col, tinted, dk))
	st.set_normal(na)
	st.add_vertex(a)
	st.set_color(_shade(b, nb, col, tinted, dk))
	st.set_normal(nb)
	st.add_vertex(b)
	st.set_color(_shade(c, nc, col, tinted, dk))
	st.set_normal(nc)
	st.add_vertex(c)


## Cor de um vértice: o desgaste do material (_tint) e, só no vidro (os outros
## materiais ganham o pó pelo dust_overlay), o pó assentado por cima do que está
## virado para cima, em manchas.
func _shade(p: Vector3, n: Vector3, col: Color, tinted: bool, dk: float) -> Color:
	if tinted:
		col = _tint.call(p, col)
	if dk > 0.0 and n.y > 0.35:
		var k := dk * smoothstep(0.35, 0.9, n.y) * (0.45 + 0.35 * _noise.get_noise_3d(p.x * 40.0, p.y * 40.0, p.z * 40.0))
		var alpha := col.a
		col = col.lerp(DUST, k)
		col.a = lerpf(alpha, 1.0, k * 0.4) if alpha < 1.0 else alpha
	return col


func _quad(st: SurfaceTool, v: Array, n: Array, col: Color) -> void:
	_tri(st, v[0], v[1], v[2], n[0], n[1], n[2], col)
	_tri(st, v[0], v[2], v[3], n[0], n[2], n[3], col)


func _tri_uv(st: SurfaceTool, v: Array, uv: Array, n: Vector3) -> void:
	var order := [0, 1, 2]
	if (v[1] - v[0]).cross(v[2] - v[0]).dot(n) > 0.0:
		order = [0, 2, 1]
	for i in order:
		st.set_normal(n)
		st.set_uv(uv[i])
		st.add_vertex(v[i])


## Superfície de revolução do perfil [(raio, altura)...] em volta do Y de xf.
func _lathe(key: String, prof: Array, xf: Transform3D, col: Color, segs := 12) -> void:
	var st := _s(key)
	var nb := xf.basis.inverse().transposed()
	var count := prof.size()
	var en: Array[Vector2] = []
	for i in count - 1:
		var d: Vector2 = prof[i + 1] - prof[i]
		en.append(Vector2(d.y, -d.x).normalized() if d.length_squared() > 1e-12 else Vector2.ZERO)
	for i in count - 1:
		if en[i] == Vector2.ZERO:
			continue
		var p0: Vector2 = prof[i]
		var p1: Vector2 = prof[i + 1]
		var n0 := _soft(en, i, i - 1)
		var n1 := _soft(en, i, i + 1)
		for s in segs:
			var a0 := TAU * s / segs
			var a1 := TAU * (s + 1) / segs
			_quad(st, [xf * _rev(p0, a0), xf * _rev(p0, a1), xf * _rev(p1, a1), xf * _rev(p1, a0)],
					[(nb * _rev(n0, a0)).normalized(), (nb * _rev(n0, a1)).normalized(),
					(nb * _rev(n1, a1)).normalized(), (nb * _rev(n1, a0)).normalized()], col)


## Arco de anel no plano XY de xf com a seção fechada prof [(raio, z)...], de a0 a
## a1, com as pontas tampadas (cambotas e cinta do timão).
func _ring_arc(key: String, prof: Array, a0: float, a1: float, segs: int, xf: Transform3D, col: Color, cap_col: Color) -> void:
	var st := _s(key)
	var nb := xf.basis.inverse().transposed()
	var count := prof.size()
	var en: Array[Vector2] = []
	for i in count - 1:
		var d: Vector2 = prof[i + 1] - prof[i]
		en.append(Vector2(d.y, -d.x).normalized())
	var at := func(p: Vector2, a: float) -> Vector3: return Vector3(cos(a) * p.x, sin(a) * p.x, p.y)
	for i in count - 1:
		var n0 := _soft(en, i, i - 1)
		var n1 := _soft(en, i, i + 1)
		for s in segs:
			var t0 := lerpf(a0, a1, float(s) / segs)
			var t1 := lerpf(a0, a1, float(s + 1) / segs)
			_quad(st, [xf * at.call(prof[i], t0), xf * at.call(prof[i], t1), xf * at.call(prof[i + 1], t1), xf * at.call(prof[i + 1], t0)],
					[(nb * at.call(n0, t0)).normalized(), (nb * at.call(n0, t1)).normalized(),
					(nb * at.call(n1, t1)).normalized(), (nb * at.call(n1, t0)).normalized()], col)
	if a1 - a0 >= TAU - 0.001:
		return
	var center := Vector2.ZERO
	for i in count - 1:
		center += prof[i]
	center /= count - 1
	for e in [[a0, -1.0], [a1, 1.0]]:
		var t: float = e[0]
		var sgn: float = e[1]
		var n := (nb * (Vector3(-sin(t), cos(t), 0.0) * sgn)).normalized()
		for i in count - 1:
			_tri(st, xf * at.call(center, t), xf * at.call(prof[i], t), xf * at.call(prof[i + 1], t), n, n, n, cap_col)


func _soft(en: Array[Vector2], i: int, j: int) -> Vector2:
	if j < 0 or j >= en.size() or en[j] == Vector2.ZERO:
		return en[i]
	if en[i].dot(en[j]) > 0.6:
		return (en[i] + en[j]).normalized()
	return en[i]


func _rev(p: Vector2, a: float) -> Vector3:
	return Vector3(cos(a) * p.x, p.y, sin(a) * p.x)


func _box(key: String, size: Vector3, xf: Transform3D, col: Color) -> void:
	var st := _s(key)
	var h := size * 0.5
	var nb := xf.basis.inverse().transposed()
	for axis in 3:
		var u := (axis + 1) % 3
		var w := (axis + 2) % 3
		for sgn in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = sgn
			var c := n * h[axis]
			var du := Vector3.ZERO
			du[u] = h[u]
			var dw := Vector3.ZERO
			dw[w] = h[w]
			var nn := (nb * n).normalized()
			_quad(st, [xf * (c - du - dw), xf * (c + du - dw), xf * (c + du + dw), xf * (c - du + dw)], [nn, nn, nn, nn], col)


func _rod(key: String, a: Vector3, b: Vector3, r: float, col: Color, sides := 8) -> void:
	var d := b - a
	var length := d.length()
	if length < 1e-5:
		return
	_lathe(key, [Vector2(0, 0), Vector2(r, 0), Vector2(r, length), Vector2(0, length)], Transform3D(_along(d), a), col, sides)


## Esfera (ou elipsoide, com scale nos três eixos de rot) de raio r em c.
func _sphere(key: String, c: Vector3, r: float, col: Color, segs := 10, scale := Vector3.ONE, rot := Basis.IDENTITY) -> void:
	var rings := maxi(3, segs / 2)
	var prof := []
	for k in rings + 1:
		var phi := -PI * 0.5 + PI * k / rings
		prof.append(Vector2(cos(phi) * r if k > 0 and k < rings else 0.0, sin(phi) * r))
	_lathe(key, prof, Transform3D(rot * Basis.from_scale(scale), c), col, segs)


## Tubo seguindo os pontos (cordas, aros, arcos); closed fecha o laço.
func _sweep(key: String, pts: Array, r: float, col: Color, sides := 6, closed := false, xf := Transform3D.IDENTITY) -> void:
	var st := _s(key)
	var n := pts.size()
	if n < 2:
		return
	var wp := []
	for p in pts:
		wp.append(xf * (p as Vector3))
	var rings := []
	var prev := Vector3.ZERO
	for i in n:
		var a: Vector3 = wp[(i - 1 + n) % n] if (closed or i > 0) else wp[i]
		var b: Vector3 = wp[(i + 1) % n] if (closed or i < n - 1) else wp[i]
		var t := (b - a).normalized()
		var nn: Vector3
		if i == 0:
			nn = t.cross(Vector3.UP if absf(t.y) < 0.95 else Vector3.RIGHT).normalized()
		else:
			nn = (prev - t * prev.dot(t)).normalized()
		prev = nn
		var bn := t.cross(nn)
		var ring := []
		for s in sides:
			var ang := TAU * s / sides
			var dir := nn * cos(ang) + bn * sin(ang)
			ring.append([wp[i] + dir * r, dir])
		rings.append([ring, t])
	var last := n if closed else n - 1
	for i in last:
		var r0: Array = rings[i][0]
		var r1: Array = rings[(i + 1) % n][0]
		for s in sides:
			var s1 := (s + 1) % sides
			_quad(st, [r0[s][0], r0[s1][0], r1[s1][0], r1[s][0]], [r0[s][1], r0[s1][1], r1[s1][1], r1[s][1]], col)
	if not closed:
		for e in [[0, -1.0], [n - 1, 1.0]]:
			var ring: Array = rings[e[0]][0]
			var cn: Vector3 = (rings[e[0]][1] as Vector3) * e[1]
			for s in sides:
				_tri(st, wp[e[0]], ring[s][0], ring[(s + 1) % sides][0], cn, cn, cn, col)


func _plane(tex: Texture2D, pos: Vector3, size: Vector2, yaw: float) -> void:
	var pm := PlaneMesh.new()
	pm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.9
	pm.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.position = pos
	mi.rotation.y = yaw
	add_child(mi)


## Painel com textura colado na parede curva (bandeira, mapa).
func _wall_panel(tex: Texture2D, deg: float, r: float, yc: float, w: float, h: float, wave: float, cutout: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 10
	var ny := 4
	var a0 := deg_to_rad(deg)
	var grid := []
	for j in ny + 1:
		var row := []
		for i in nx + 1:
			var u := float(i) / nx
			var v := float(j) / ny
			var a := a0 + (u - 0.5) * w / r
			var rr := r - wave * u * (0.5 + 0.5 * sin(u * 9.0 + v * 2.0))
			row.append([Vector3(cos(a) * rr, yc + (0.5 - v) * h, sin(a) * rr), Vector2(u, v), -Vector3(cos(a), 0.0, sin(a))])
		grid.append(row)
	for j in ny:
		for i in nx:
			var q := [grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]]
			_tri_uv(st, [q[0][0], q[1][0], q[2][0]], [q[0][1], q[1][1], q[2][1]], q[0][2])
			_tri_uv(st, [q[0][0], q[2][0], q[3][0]], [q[0][1], q[2][1], q[3][1]], q[0][2])
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.92
	if cutout:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.5
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)


func _label(text: String, pos: Vector3, b: Basis, size: int, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = TextStyle.FONT
	l.font_size = size
	l.pixel_size = 0.0022
	l.modulate = col
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.transform = Transform3D(b, pos)
	add_child(l)


func _col_box(size: Vector3, xf: Transform3D) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.transform = xf
	add_child(col)


func _col_cyl(r: float, h: float, base: Vector3) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = h
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = base + Vector3.UP * h * 0.5
	add_child(col)
