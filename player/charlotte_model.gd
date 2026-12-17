extends "res://player/dog_model.gd"
## Charlotte, a vira-lata caramelo de coleira cinza que mora perto do farol:
## modelo 3D `charlotte.glb` (malha estática gerada a partir de uma foto, sem
## esqueleto nem animações). O esqueleto, os pesos e as poses são do
## dog_model.gd; aqui fica só onde está cada parte do corpo dela na malha
## (unidades da malha, já alinhada, olhando para +Z; +X é a esquerda dela).


func _init() -> void:
	mesh_scene = preload("res://player/claire/charlotte.glb")
	# as costas ficam a ~1,41 unidade das patas: 0,62 m, uns 3 cm mais alta que
	# o Cebola, como a Charlotte de verdade
	meters_per_unit = 0.44
	# ela é bem mais magra que o Cebola: o corpo e as patas afinam de lado
	slim = 0.8
	# na malha ela está atravessada, ~53° de lado
	align_yaw = 0.933
	# na foto a cabeça está virada ~18° para a esquerda dela
	neck_fix = -0.10
	head_fix = -0.22
	mid_x = -0.11
	feet_y = -0.88
	# meio entre as patas da frente e as de trás
	center_z = -0.03
	pivot_height = 0.40
	eye_height = 0.66
	leg_x = [0.035, -0.28, 0.135, -0.33]
	front_joints = [Vector3(0, 0.10, 0.44), Vector3(0, -0.22, 0.43), Vector3(0, -0.70, 0.45)]
	rear_joints = [Vector3(0, 0.12, -0.60), Vector3(0, -0.28, -0.555), Vector3(0, -0.57, -0.69)]
	body_bones = [
		Vector3(mid_x, 0.15, -0.55),  # bacia
		Vector3(mid_x, 0.15, 0.25),   # peito
		Vector3(mid_x, 0.33, 0.52),   # pescoço
		Vector3(-0.05, 0.62, 0.78),   # cabeça (já um pouco para a esquerda)
		Vector3(-0.06, 0.43, -0.80),  # rabo
		Vector3(-0.06, 0.57, -1.05),  # ponta do rabo
	]
	# as patas da frente descem um pouco para a frente; a de trás vai para trás
	# até o jarrete e volta até a pata
	front_leg_z = [[-0.87, -0.8, -0.7, -0.6, -0.3, 0.1], [0.55, 0.51, 0.45, 0.42, 0.447, 0.43]]
	rear_leg_z = [[-0.87, -0.75, -0.6, -0.5, -0.4, -0.3, -0.15, 0.1], [-0.60, -0.65, -0.684, -0.67, -0.61, -0.558, -0.55, -0.55]]
	front_split_z = -0.05
	leg_top = [-0.22, -0.10]
	leg_fade = [0.22, 0.30]
	knee_y = [-0.22, -0.28]
	ankle_y = [-0.70, -0.57]
	# o rabo vai para trás e para cima, e abana de lado em torno deste eixo
	wag_axis = Vector3(0.0, 0.85, 0.52)
	sit_drop = 0.70
	fur_tint = Color(1.0, 1.0, 1.0)
	fur_roughness = 0.7
	fur_rim = 0.3


## Rabo: atrás da garupa (que termina em z = -0,75) e acima das coxas.
func _tail_weight(p: Vector3) -> float:
	return smoothstep(-0.74, -0.82, p.z) * smoothstep(0.26, 0.34, p.y)


func _tail_tip(p: Vector3) -> float:
	return smoothstep(-0.98, -1.08, p.z)


## Pescoço: à frente de um plano que vai da cernelha até o encontro do peito com
## a garganta.
func _neck_weight(p: Vector3) -> float:
	return smoothstep(0.74, 0.88, p.z + 0.72 * p.y) * smoothstep(0.0, 0.15, p.y)


## Cabeça: à frente de um plano atrás das orelhas e da mandíbula, e as orelhas.
func _head_weight(p: Vector3) -> float:
	return maxf(smoothstep(0.85, 0.93, p.z + 0.2 * p.y) * smoothstep(0.20, 0.30, p.y),
			smoothstep(0.66, 0.72, p.y) * smoothstep(0.64, 0.70, p.z))


func _chest_weight(p: Vector3) -> float:
	return smoothstep(-0.20, 0.10, p.z)


## Ao afinar, a cabeça fica como está e o pescoço afina aos poucos até ela.
func _slim_keep(p: Vector3) -> float:
	return smoothstep(0.60, 0.85, p.z + 0.2 * p.y)
