## Teste de regressão do SaveManager. Uso: godot --headless -s tests/test_save_manager.gd
extends SceneTree

const SAVE := "user://savegame.json"
var _script: GDScript = load("res://scripts/systems/save_manager.gd")
var _failures := 0


class FakeApi:
	var received: Dictionary = {}
	func apply_settings(settings: Dictionary) -> void:
		received = settings


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		printerr("FALHOU: ", what)


func _write(text: String) -> void:
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _open_manager() -> Node:
	var manager: Node = _script.new()
	manager.load_game()
	var order: Array[StringName] = [&"level_001", &"level_002"]
	manager.set_level_order(order)
	return manager


func _initialize() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)

	var first := _open_manager()
	_check(first.complete_level(&"level_001", 5000), "concluir fase")
	_check(first.record_player_impact(), "registrar impacto")
	_check(first.save_game(), "salvar ao fim da tentativa")
	first.free()

	var second := _open_manager()
	_check(second.is_level_completed(&"level_001"), "progresso mantido ao reabrir")
	_check(second.is_level_unlocked(&"level_002"), "próxima fase liberada")
	_check(second.get_best_time(&"level_001") == 5000, "recorde mantido")
	_check(second.get_total_impacts() == 1, "impactos mantidos")
	var api := FakeApi.new()
	second.apply_settings(api)
	_check(api.received.has("camera_smoothing") and api.received.has("screen_shake") and api.received.size() == 2, "apply_settings segue o contrato")
	second.free()

	_write('{"version":1,"progress":{"completed_levels":["level_999"]},"settings":{}}')
	var partial := _open_manager()
	_check(partial.complete_level(&"level_001", 4000), "save parcial recebe os padrões")
	_check(partial.is_level_completed(&"level_999"), "ID desconhecido preservado")
	partial.free()

	var future := '{"version":2,"formato_novo":true}'
	_write(future)
	var newer := _open_manager()
	_check(not newer.save_game(), "versão futura não grava")
	_check(FileAccess.get_file_as_string(SAVE) == future, "versão futura intacta")
	newer.free()

	if _failures == 0:
		print("TESTES OK")
	quit(1 if _failures > 0 else 0)
