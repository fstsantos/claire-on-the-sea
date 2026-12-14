extends Node3D
## O mar: a água (um plano enorme com o shader de ondas e espuma na beira), a
## maré subindo e descendo, o barulho das ondas (abafado embaixo d'água), os
## respingos de quando a Claire cai na água, a esteira enquanto ela nada na
## superfície e a correnteza que não deixa ela ir longe demais da ilha.
##
## Avisa quando a câmera entra ou sai da água (underwater_changed) e quando a
## correnteza começa a empurrar (message).

signal underwater_changed(under: bool)
## Texto para mostrar na tela.
signal message(text: String, seconds: float)

const Terrain := preload("res://world/terrain.gd")
const AudioGen := preload("res://world/audio_gen.gd")
const WaterShader := preload("res://world/water.gdshader")

## Raio a partir do qual a correnteza devolve a Claire para a ilha.
const SEA_LIMIT := 305.0
const TIDE_BASE := 0.07
const TIDE_RANGE := 0.07

## Nível médio do mar (/mare); a maré oscila TIDE_RANGE em volta dele.
var tide_base := TIDE_BASE
var water: MeshInstance3D
## Quem nada (a Claire), de follow(): respingos, esteira e correnteza.
var swimmer: CharacterBody3D

var _time := 0.0
var _under := false
var _limit_warned := 0.0
var _ocean: AudioStreamPlayer
var _splash: CPUParticles3D
var _splash_sound: AudioStreamPlayer
var _wake: CPUParticles3D


func build(terrain: StaticBody3D) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = WaterShader
	mat.set_shader_parameter("height_tex", terrain.height_texture)
	mat.set_shader_parameter("height_origin", -Terrain.SIZE * 0.5)
	mat.set_shader_parameter("height_step", Terrain.SIZE / Terrain.CELLS)
	mat.set_shader_parameter("height_n", float(Terrain.CELLS + 1))
	mat.set_shader_parameter("normal_tex", _noise_texture(0.03, true))
	mat.set_shader_parameter("foam_tex", _noise_texture(0.02, false))
	var plane := PlaneMesh.new()
	plane.size = Vector2(6000.0, 6000.0)
	plane.material = mat
	water = MeshInstance3D.new()
	water.name = "Water"
	water.mesh = plane
	water.position.y = TIDE_BASE
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)

	_ocean = AudioStreamPlayer.new()
	_ocean.stream = AudioGen.ocean()
	_ocean.volume_db = -9.0
	add_child(_ocean)
	_ocean.play()
	_splash_sound = AudioStreamPlayer.new()
	_splash_sound.stream = AudioGen.splash()
	_splash_sound.volume_db = -4.0
	add_child(_splash_sound)
	_build_particles()


## Altura da água agora (com a maré).
func level() -> float:
	return water.position.y


## Passa a acompanhar quem nada: respingo quando ela cai na água, esteira e correnteza.
func follow(p_swimmer: CharacterBody3D) -> void:
	swimmer = p_swimmer
	swimmer.splashed.connect(_on_splash)


func _noise_texture(frequency: float, normal_map: bool) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_octaves = 3
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.as_normal_map = normal_map
	tex.bump_strength = 5.0
	tex.generate_mipmaps = true
	tex.noise = noise
	return tex


func _drop_mesh(radius: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 6
	m.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.92, 0.98, 1.0)
	m.material = mat
	return m


func _build_particles() -> void:
	_splash = CPUParticles3D.new()
	_splash.emitting = false
	_splash.one_shot = true
	_splash.amount = 60
	_splash.lifetime = 1.0
	_splash.explosiveness = 0.95
	_splash.direction = Vector3.UP
	_splash.spread = 38.0
	_splash.initial_velocity_min = 2.0
	_splash.initial_velocity_max = 5.5
	_splash.gravity = Vector3(0, -9.8, 0)
	_splash.scale_amount_min = 0.5
	_splash.scale_amount_max = 1.6
	_splash.mesh = _drop_mesh(0.045)
	add_child(_splash)

	_wake = CPUParticles3D.new()
	_wake.emitting = false
	_wake.amount = 40
	_wake.lifetime = 1.1
	_wake.direction = Vector3.UP
	_wake.spread = 80.0
	_wake.initial_velocity_min = 0.5
	_wake.initial_velocity_max = 1.6
	_wake.gravity = Vector3(0, -6.0, 0)
	_wake.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_wake.emission_sphere_radius = 0.35
	_wake.scale_amount_min = 0.4
	_wake.scale_amount_max = 1.0
	_wake.mesh = _drop_mesh(0.035)
	add_child(_wake)


func _on_splash(strength: float) -> void:
	_splash.position = Vector3(swimmer.global_position.x, level() + 0.05, swimmer.global_position.z)
	_splash.amount = int(30 + 50 * strength)
	_splash.restart()
	_splash_sound.volume_db = lerpf(-14.0, -3.0, strength)
	_splash_sound.play()


func _process(delta: float) -> void:
	_time += delta
	water.position.y = tide_base + TIDE_RANGE * sin(_time * 0.8)

	var cam := get_viewport().get_camera_3d()
	var under := cam != null and cam.global_position.y < water.position.y - 0.03
	if under != _under:
		_under = under
		_ocean.volume_db = -22.0 if under else -9.0
		_ocean.pitch_scale = 0.55 if under else 1.0
		underwater_changed.emit(under)

	if not swimmer:
		return

	# Respingos enquanto ela nada na superfície.
	var speed := Vector2(swimmer.velocity.x, swimmer.velocity.z).length()
	_wake.emitting = swimmer.swimming and not swimmer.underwater and speed > 0.8
	_wake.position = Vector3(swimmer.global_position.x, water.position.y, swimmer.global_position.z)

	# Correnteza: não deixa nadar para longe demais da ilha.
	var flat := Vector2(swimmer.global_position.x, swimmer.global_position.z)
	var dist := flat.length()
	_limit_warned -= delta
	if dist > SEA_LIMIT:
		var push := -flat.normalized() * (dist - SEA_LIMIT) * 0.6 * delta
		swimmer.global_position += Vector3(push.x, 0.0, push.y)
		if _limit_warned <= 0.0:
			_limit_warned = 8.0
			message.emit("A correnteza está forte demais... melhor voltar para a ilha.", 4.0)
