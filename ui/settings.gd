extends RefCounted
## Opções do jogo (menu Opções), salvas em user://opcoes.cfg.

const PATH := "user://opcoes.cfg"
const DEFAULTS := {
	"volume": 0.8,
	"sensitivity": 1.0,
	"invert_y": false,
	"fullscreen": true,
}
const BASE_SENSITIVITY := 0.004


static func load_values() -> Dictionary:
	var v := DEFAULTS.duplicate()
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for k in DEFAULTS:
			v[k] = cfg.get_value("opcoes", k, DEFAULTS[k])
	return v


## Grava as opções do menu sem apagar as que ficam fora dele (como a fonte).
static func save_values(v: Dictionary) -> void:
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	for k in v:
		cfg.set_value("opcoes", k, v[k])
	cfg.save(PATH)


## Uma opção avulsa, que não está no menu Opções (a fonte, trocada no console).
static func load_value(key: String, default: Variant) -> Variant:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return default
	return cfg.get_value("opcoes", key, default)


static func save_value(key: String, value: Variant) -> void:
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	cfg.set_value("opcoes", key, value)
	cfg.save(PATH)


## Aplica volume e tela cheia; com o player, também a câmera.
static func apply(v: Dictionary, player: Node = null) -> void:
	var vol: float = v.volume
	AudioServer.set_bus_mute(0, vol <= 0.001)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(vol, 0.001)))
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	if full != bool(v.fullscreen):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if v.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	if player:
		var rig := player.get_node("CameraRig")
		rig.mouse_sensitivity = BASE_SENSITIVITY * float(v.sensitivity)
		rig.invert_y = bool(v.invert_y)
