extends Node3D
## Câmera orbital em terceira pessoa.
## Este nó fica na altura da cabeça e gira no eixo Y (yaw).
## O SpringArm3D filho gira no eixo X (pitch) e encurta ao colidir,
## para a câmera não atravessar o terreno e as pedras.

@export var mouse_sensitivity := 0.004
## Inverte o olhar para cima/baixo do mouse (menu Opções).
@export var invert_y := false
## Velocidade de giro pelo analógico direito, em rad/s.
@export var stick_sensitivity := 3.6
@export_range(-89.0, 0.0) var min_pitch_deg := -70.0
@export_range(0.0, 89.0) var max_pitch_deg := 40.0
@export var min_distance := 2.0
@export var max_distance := 9.0
@export var zoom_step := 0.5
## Suavização do zoom (maior = mais rápido).
@export var zoom_smoothing := 10.0

@onready var arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D

var _target_distance: float
var _capture := true
## Mira da missão: câmera mais perto, por cima do ombro direito, giro limitado
## (yaw_center ± yaw_limit) e o botão direito do mouse aproxima a vista.
var aiming := false
var yaw_center := 0.0
var yaw_limit := -1.0
var _saved := {}
var _zoom_held := false
var _fov := 65.0
## Mira: a câmera fica por cima do ombro direito; virando muito para a esquerda
## ela passa para o ombro esquerdo (senão encosta no guarda-corpo da varanda).
var _left_shoulder := false


func _ready() -> void:
	_target_distance = arm.spring_length
	_fov = camera.fov
	var body := get_parent() as CollisionObject3D
	if body:
		arm.add_excluded_object(body.get_rid())
	_capture = not OS.get_cmdline_user_args().has("--no-capture")
	if _capture:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

	if event is InputEventMouseMotion and captured:
		var rel: Vector2 = event.relative
		if invert_y:
			rel.y = -rel.y
		_rotate(rel * mouse_sensitivity)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_zoom_held = event.pressed and aiming
	elif event is InputEventMouseButton and event.pressed:
		if not captured and _capture:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif aiming:
			pass
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_target_distance = maxf(_target_distance - zoom_step, min_distance)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_target_distance = minf(_target_distance + zoom_step, max_distance)
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _process(delta: float) -> void:
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if look != Vector2.ZERO:
		_rotate(look * stick_sensitivity * delta)

	arm.spring_length = lerpf(arm.spring_length, _target_distance, minf(zoom_smoothing * delta, 1.0))
	var fov := _fov
	if aiming:
		fov = AIM_FOV_ZOOM if _zoom_held else AIM_FOV
		var turned := angle_difference(yaw_center, rotation.y)
		if _left_shoulder and turned < deg_to_rad(15.0):
			_left_shoulder = false
		elif not _left_shoulder and turned > deg_to_rad(30.0):
			_left_shoulder = true
		var h := -AIM_OFFSET if _left_shoulder else AIM_OFFSET
		camera.h_offset = lerpf(camera.h_offset, h, minf(5.0 * delta, 1.0))
	camera.fov = lerpf(camera.fov, fov, minf(8.0 * delta, 1.0))


## Perto o bastante para a câmera não entrar na lanterna atrás dela.
const AIM_DISTANCE := 1.1
const AIM_OFFSET := 0.7
const AIM_FOV := 60.0
const AIM_FOV_ZOOM := 32.0


## Liga ou desliga a mira. Ligando, guarda o jeito de antes (distância, limites)
## para voltar igual; `center` é para onde a câmera fica virada (o mar).
func set_aim(on: bool, center := 0.0, limit := -1.0) -> void:
	if on == aiming:
		return
	aiming = on
	if on:
		_saved = {"dist": _target_distance, "min": min_pitch_deg, "max": max_pitch_deg}
		_target_distance = AIM_DISTANCE
		arm.spring_length = AIM_DISTANCE
		camera.h_offset = AIM_OFFSET
		_left_shoulder = false
		min_pitch_deg = -30.0
		max_pitch_deg = 55.0
		yaw_center = center
		yaw_limit = limit
		rotation.y = center
		arm.rotation.x = deg_to_rad(8.0)
	else:
		_target_distance = _saved.get("dist", 4.5)
		min_pitch_deg = _saved.get("min", -70.0)
		max_pitch_deg = _saved.get("max", 40.0)
		camera.h_offset = 0.0
		yaw_limit = -1.0
		_zoom_held = false
		arm.rotation.x = clampf(arm.rotation.x, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))


## amount.x > 0 gira para a direita; amount.y > 0 olha para baixo.
func _rotate(amount: Vector2) -> void:
	rotation.y = wrapf(rotation.y - amount.x, -PI, PI)
	if yaw_limit >= 0.0:
		var off := clampf(angle_difference(yaw_center, rotation.y), -yaw_limit, yaw_limit)
		rotation.y = wrapf(yaw_center + off, -PI, PI)
	arm.rotation.x = clampf(arm.rotation.x - amount.y, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
