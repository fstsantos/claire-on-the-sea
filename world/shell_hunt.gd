extends Node3D
## A caça às conchas: espalha as conchas pela ilha (praia, colinas, fundo do mar,
## ilhota e a última na ponta do píer), conta as achadas, toca o "plim" (cada
## concha um pouquinho mais aguda) e manda as mensagens da primeira e da última.
## As conchas ficam no grupo "shells" (veja shell.gd).

## O placar mudou.
signal count_changed(found: int, total: int)
## Texto para mostrar na tela.
signal message(text: String, seconds: float)

const ShellScript := preload("res://world/shell.gd")
const AudioGen := preload("res://world/audio_gen.gd")
const Terrain := preload("res://world/terrain.gd")

var total := 0
var found := 0

var _terrain: StaticBody3D
var _spots: Array[Vector3] = []
var _chime: AudioStreamPlayer


## Espalha as conchas nos lugares sorteados na planta da ilha (island_plan.gd)
## e põe a última em `pier_end`.
func build(plan: RefCounted, pier_end: Vector3) -> void:
	_terrain = plan.terrain
	_chime = AudioStreamPlayer.new()
	_chime.stream = AudioGen.chime()
	_chime.volume_db = -6.0
	add_child(_chime)
	var groups := [
		# [quantidade, altura mínima, altura máxima, raio, distância entre conchas, centro]
		[8, 0.25, 1.7, 120.0, 22.0, Vector2.ZERO],
		[4, 2.8, 20.0, 80.0, 18.0, Vector2.ZERO],
		[5, -6.5, -2.0, 150.0, 30.0, Vector2.ZERO],
		[2, 0.3, 5.0, 13.0, 7.0, Terrain.ISLET_POS],
	]
	for group in groups:
		for i in group[0]:
			var p := _shell_spot(plan, group[1], group[2], group[3], group[4], group[5])
			if p.is_finite():
				_add(p)
	_add(pier_end)
	count_changed.emit(found, total)


func _shell_spot(plan: RefCounted, min_h: float, max_h: float, max_r: float, apart: float, center := Vector2.ZERO) -> Vector3:
	for attempt in 60:
		var p: Vector3 = plan.spot(min_h, max_h, 2.0, max_r, center)
		if not p.is_finite():
			break
		var ok := true
		for q in _spots:
			if q.distance_to(p) < apart:
				ok = false
				break
		if ok:
			_spots.append(p)
			return p
		plan.release_last()
	return Vector3.INF


func _add(p: Vector3) -> void:
	var shell := Area3D.new()
	shell.set_script(ShellScript)
	shell.position = p + Vector3(0, 0.55, 0)
	shell.add_to_group("shells")
	add_child(shell)
	shell.collected.connect(_on_collected)
	total += 1


func _on_collected(_shell: Area3D) -> void:
	found += 1
	count_changed.emit(found, total)
	_chime.pitch_scale = 1.0 + 0.03 * found
	_chime.play()
	if found >= total:
		message.emit("Você encontrou todas as conchas! A ilha é toda sua.", 10.0)
	elif found == 1:
		message.emit("Primeira concha! Siga os fachos de luz para achar as outras.", 5.0)


# --- usado pelo console ---

## Conchas ainda não coletadas.
func all() -> Array:
	var out := []
	for s in get_tree().get_nodes_in_group("shells"):
		if not s.is_queued_for_deletion():
			out.append(s)
	return out


## Põe mais uma concha no chão em (x, z).
func add_at(x: float, z: float) -> void:
	_add(Vector3(x, _terrain.height(x, z), z))
	count_changed.emit(found, total)


## Coleta uma concha como se a Claire tivesse passado nela.
func collect(shell: Area3D) -> void:
	shell.collected.emit(shell)
	shell.queue_free()


## Tira todas as conchas que faltam (e elas deixam de contar no total).
func remove_all() -> int:
	var left := all()
	for s in left:
		s.queue_free()
	total -= left.size()
	count_changed.emit(found, total)
	return left.size()
