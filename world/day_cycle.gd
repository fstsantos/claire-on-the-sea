extends Node3D
## O céu e o relógio do jogo: ambiente (céu, luz ambiente, correção de cor,
## névoa), sol, lua e a hora do dia.
##
## Toda partida começa às 6h, com o sol nascendo atrás do mar; um dia inteiro
## dura `day_minutes` minutos de verdade. Perto do horizonte a luz do sol cai e
## fica alaranjada; abaixo dele o céu escurece, aparecem estrelas e a lua (do
## lado oposto ao sol) ilumina a ilha de leve. A névoa acompanha o céu, e muda
## toda quando a câmera entra na água (set_underwater).

## A hora mudou (texto "hh:mm"; avisa todo quadro, quem ouve compara).
signal clock_changed(text: String)

const Props := preload("res://world/props.gd")
const SkyShader := preload("res://world/sky.gdshader")

## Hora em que o jogo começa: o sol nascendo atrás do mar, ao lado do farol.
const START_HOUR := 6.0
## Altura máxima do sol (ao meio-dia), em graus.
const NOON_ELEVATION := 70.0
## Direção do sol às 6h; ela gira 15° por hora.
const START_DIRECTION := -84.5

var env: Environment
var sun: DirectionalLight3D
## Luz fraca e azulada da lua, acesa só quando o sol se põe.
var moon: DirectionalLight3D
var sky_mat: ShaderMaterial
## 1 de dia, 0 de noite (mesma conta do céu, pela altura do sol).
var daylight := 1.0
## Força do pôr do sol (0 com o sol alto ou bem abaixo do horizonte).
var dusk := 0.0
## Relógio do jogo, em horas (0–24).
var time_of_day := START_HOUR
## Duração de um dia inteiro (24 h do jogo) em minutos de verdade.
var day_minutes := 60.0
## Falso quando o /sol ou o /hora parar congelam o sol.
var clock_running := true
## Multiplicador da densidade da névoa (/nevoa).
var fog_scale := 1.0
## Segundos desde o começo da partida.
var play_time := 0.0
## A câmera está embaixo d'água (a névoa fica verde-azulada e bem fechada).
var underwater := false


func build() -> void:
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = SkyShader
	sky_mat.set_shader_parameter("noise_a", Props.noise_texture(0.004, false, 31, 6.0, 5, true))
	sky_mat.set_shader_parameter("noise_b", Props.noise_texture(0.007, false, 77, 6.0, 5, true))
	var sky := Sky.new()
	sky.sky_material = sky_mat

	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.2
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.1
	# Correção de cor: menos saturação e mais contraste, para um ar mais cru e realista.
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.84
	env.adjustment_contrast = 1.1
	_set_fog(false)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-27.0, -62.0, 0.0)
	sun.light_color = Color(1.0, 0.88, 0.7)
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 170.0
	add_child(sun)

	moon = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color(0.62, 0.7, 0.95)
	moon.shadow_enabled = true
	moon.shadow_blur = 2.0
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = 120.0
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(moon)
	_apply_clock()


func _set_fog(under: bool) -> void:
	env.fog_enabled = true
	if under:
		env.fog_light_color = Color(0.03, 0.26, 0.3) * lerpf(0.12, 1.0, daylight)
		env.fog_density = 0.075 * fog_scale
		env.fog_aerial_perspective = 0.0
		env.fog_sky_affect = 1.0
		env.fog_sun_scatter = 0.0
	else:
		# A bruma acompanha o céu: clara de dia, alaranjada no poente, quase preta à noite.
		var haze := Color(0.72, 0.74, 0.7).lerp(Color(0.85, 0.55, 0.38), dusk * 0.6)
		env.fog_light_color = Color(0.025, 0.035, 0.06).lerp(haze, daylight)
		env.fog_density = 0.0014 * fog_scale
		env.fog_aerial_perspective = 0.35
		env.fog_sky_affect = 0.0
		env.fog_sun_scatter = 0.15


## A câmera entrou ou saiu da água.
func set_underwater(value: bool) -> void:
	underwater = value
	_set_fog(value)


## Refaz a névoa (depois de mudar o fog_scale).
func refresh_fog() -> void:
	_set_fog(underwater)


## Sol: elevação acima do horizonte e direção, em graus. Perto do horizonte a luz
## cai e fica alaranjada; abaixo dele o céu escurece, aparecem estrelas e a lua
## (do lado oposto ao sol) passa a iluminar a ilha de leve.
func set_sun(elevation: float, direction: float) -> void:
	sun.rotation_degrees = Vector3(-elevation, direction, 0.0)
	var day := smoothstep(-4.0, 25.0, elevation)
	var low := 1.0 - smoothstep(2.0, 20.0, elevation)
	sun.light_energy = lerpf(0.0, 1.7, day)
	sun.light_color = Color(1.0, 0.88, 0.7).lerp(Color(1.0, 0.52, 0.28), low)
	sun.visible = sun.light_energy > 0.005
	var y := sin(deg_to_rad(elevation))
	daylight = smoothstep(-0.18, 0.25, y)
	dusk = smoothstep(-0.16, -0.02, y) * (1.0 - smoothstep(0.03, 0.32, y))
	# O ambiente vem do céu, que fica muito mais escuro à noite: compensa um pouco.
	env.ambient_light_energy = lerpf(2.2, 0.9, daylight)
	moon.rotation_degrees = Vector3(-38.0, direction + 180.0, 0.0)
	moon.light_energy = 0.32 * (1.0 - smoothstep(-6.0, 6.0, elevation))
	moon.visible = moon.light_energy > 0.005
	# Para onde olhar para ver cada um: o contrário do sentido da luz (-Z).
	sky_mat.set_shader_parameter("sun_dir", sun.basis.z)
	sky_mat.set_shader_parameter("moon_dir", moon.basis.z)
	if env.fog_enabled:
		_set_fog(underwater)


## Sol para a hora do relógio: nasce às 6h, sobe até NOON_ELEVATION ao meio-dia,
## se põe às 18h e fica abaixo do horizonte a noite toda; a direção gira 15° por hora.
func _apply_clock() -> void:
	var elevation := NOON_ELEVATION * sin((time_of_day - 6.0) / 24.0 * TAU)
	var direction := wrapf(START_DIRECTION + (time_of_day - START_HOUR) * 15.0, -180.0, 180.0)
	set_sun(elevation, direction)
	clock_changed.emit(clock_text())


## Muda a hora do relógio (0–24) e põe o sol no lugar.
func set_time(hours: float) -> void:
	time_of_day = fposmod(hours, 24.0)
	_apply_clock()


func clock_text() -> String:
	var minutes := int(time_of_day * 60.0) % (24 * 60)
	return "%02d:%02d" % [minutes / 60, minutes % 60]


func _process(delta: float) -> void:
	play_time += delta
	if clock_running and day_minutes > 0.0:
		time_of_day = fposmod(time_of_day + delta * 24.0 / (day_minutes * 60.0), 24.0)
		_apply_clock()
