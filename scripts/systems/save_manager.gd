extends Node
## Gerencia o progresso e as configurações persistentes de Gravidade Zero.
## Independente do GameAPI: a ordem das fases é fornecida externamente.

signal data_loaded
signal data_saved
signal save_failed(message: String)
signal level_completed(level_id: StringName)

const SAVE_PATH := "user://savegame.json"
const TEMP_PATH := "user://savegame.tmp"
const SAVE_VERSION := 1

const DEFAULT_SETTINGS := {
	"camera_smoothing": 0.5,
	"screen_shake": true,
	"audio_master": 1.0,
	"audio_music": 0.8,
	"audio_sfx": 1.0
}

var _data: Dictionary = {}
var _level_order: Array[StringName] = []
var _loaded := false
var _read_only := false


func _ready() -> void:
	load_game()


# -------------------------------------------------------------------
# CONFIGURAÇÃO DA ORDEM DAS FASES
# -------------------------------------------------------------------

## Recebe a ordem oficial de fases, sem depender do GameAPI.
## IDs devem ser StringName; a ordem recebida é respeitada.
func set_level_order(level_ids: Array[StringName]) -> void:
	_level_order = level_ids.duplicate()

	if _level_order.is_empty():
		return

	var progress: Dictionary = _data.get("progress", {})
	var unlocked: Array = progress.get("unlocked_levels", [])

	# O primeiro nível sempre deve estar desbloqueado.
	var first_id := String(_level_order[0])
	if not unlocked.has(first_id):
		unlocked.append(first_id)
		progress["unlocked_levels"] = unlocked
		_data["progress"] = progress
		save_game()


func get_level_order() -> Array[StringName]:
	return _level_order.duplicate()


# -------------------------------------------------------------------
# DADOS PADRÃO E VALIDAÇÃO
# -------------------------------------------------------------------

func _create_default_data() -> Dictionary:
	var first_level := "level_001"

	if not _level_order.is_empty():
		first_level = String(_level_order[0])

	return {
		"version": SAVE_VERSION,
		"progress": {
			"unlocked_levels": [first_level],
			"completed_levels": [],
			"best_times": {},
			"total_impacts": 0
		},
		"settings": DEFAULT_SETTINGS.duplicate(true)
	}


func _is_number(value: Variant) -> bool:
	return value is int or value is float


## Valida um save da versão atual. Versões futuras são tratadas antes.
func _validate_data(value: Dictionary) -> bool:
	if not value.get("progress") is Dictionary or not value.get("settings") is Dictionary:
		return false

	var progress: Dictionary = value["progress"]
	var settings: Dictionary = value["settings"]

	for key in ["unlocked_levels", "completed_levels"]:
		var list: Variant = progress.get(key, [])
		if not list is Array:
			return false
		for id in list:
			if not id is String:
				return false

	var best_times: Variant = progress.get("best_times", {})
	if not best_times is Dictionary:
		return false
	for time in best_times.values():
		if not _is_number(time):
			return false

	if not _is_number(progress.get("total_impacts", 0)):
		return false

	for key in settings:
		if key == "screen_shake" and not settings[key] is bool:
			return false
		if key != "screen_shake" and DEFAULT_SETTINGS.has(key) and not _is_number(settings[key]):
			return false

	return true


func _merge_defaults(loaded_data: Dictionary) -> Dictionary:
	var result := _create_default_data()

	# Preserva campos adicionais e IDs desconhecidos.
	for key in loaded_data:
		if key != "progress" and key != "settings":
			result[key] = loaded_data[key]

	result["progress"].merge(loaded_data["progress"], true)
	result["settings"].merge(loaded_data["settings"], true)

	# JSON não distingue inteiros: restaura os tipos do formato v1.
	var progress: Dictionary = result["progress"]
	progress["total_impacts"] = int(progress["total_impacts"])
	var best_times: Dictionary = progress["best_times"]
	for id in best_times:
		best_times[id] = int(best_times[id])

	return result


# -------------------------------------------------------------------
# CARREGAMENTO
# -------------------------------------------------------------------

func load_game() -> bool:
	_loaded = false
	_read_only = false

	if not FileAccess.file_exists(SAVE_PATH):
		_data = _create_default_data()
		_loaded = true
		save_game()
		data_loaded.emit()
		return true

	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)

	if file == null:
		_data = _create_default_data()
		save_failed.emit("Não foi possível abrir o arquivo de save.")
		return false

	var content := file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(content)

	# Uma versão futura é preservada antes de validar o formato, que pode ter mudado.
	if parsed is Dictionary and _is_number(parsed.get("version")) and int(parsed["version"]) > SAVE_VERSION:
		_data = _create_default_data()
		_read_only = true
		_loaded = true
		data_loaded.emit()
		return true

	if not parsed is Dictionary or not _is_number(parsed.get("version")) \
	or int(parsed["version"]) < 1 or not _validate_data(parsed):
		# Sem cópia de segurança, o arquivo original não é sobrescrito.
		_read_only = not _preserve_invalid_save()
		_data = _create_default_data()
		_loaded = true
		save_game()
		data_loaded.emit()
		return false

	_data = _merge_defaults(parsed)
	_loaded = true

	data_loaded.emit()
	return true


func _preserve_invalid_save() -> bool:
	var timestamp := str(Time.get_unix_time_from_system())
	var backup_path := "user://savegame.invalid." + timestamp + ".json"

	var error := DirAccess.copy_absolute(
		ProjectSettings.globalize_path(SAVE_PATH),
		ProjectSettings.globalize_path(backup_path)
	)

	if error != OK:
		save_failed.emit("Não foi possível preservar o save inválido.")

	return error == OK


# -------------------------------------------------------------------
# GRAVAÇÃO
# -------------------------------------------------------------------

func save_game() -> bool:
	if not _loaded:
		return false

	if _read_only:
		save_failed.emit("Gravação bloqueada para proteger o save existente.")
		return false

	_data["version"] = SAVE_VERSION

	var json := JSON.stringify(_data, "\t")

	var file := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if file == null:
		save_failed.emit("Não foi possível criar o arquivo temporário.")
		return false

	file.store_string(json)
	file.flush()

	var write_error := file.get_error()
	file.close()

	if write_error != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_PATH))
		save_failed.emit("Falha ao gravar o arquivo temporário.")
		return false

	var temp_absolute := ProjectSettings.globalize_path(TEMP_PATH)
	var save_absolute := ProjectSettings.globalize_path(SAVE_PATH)

	var error := DirAccess.rename_absolute(temp_absolute, save_absolute)

	if error != OK:
		save_failed.emit("Não foi possível substituir o arquivo de save.")
		return false

	data_saved.emit()
	return true


# -------------------------------------------------------------------
# PROGRESSO
# -------------------------------------------------------------------

func is_level_unlocked(level_id: StringName) -> bool:
	var progress: Dictionary = _data.get("progress", {})
	var unlocked: Array = progress.get("unlocked_levels", [])

	return unlocked.has(String(level_id))


func is_level_completed(level_id: StringName) -> bool:
	var progress: Dictionary = _data.get("progress", {})
	var completed: Array = progress.get("completed_levels", [])

	return completed.has(String(level_id))


func get_completed_levels() -> Array[StringName]:
	var result: Array[StringName] = []
	var progress: Dictionary = _data.get("progress", {})

	for id in progress.get("completed_levels", []):
		result.append(StringName(id))

	return result


func get_unlocked_levels() -> Array[StringName]:
	var result: Array[StringName] = []
	var progress: Dictionary = _data.get("progress", {})

	for id in progress.get("unlocked_levels", []):
		result.append(StringName(id))

	return result


## Conclui uma fase, registra o tempo e libera a próxima.
## time_ms deve ser o tempo total da tentativa em milissegundos.
func complete_level(level_id: StringName, time_ms: int) -> bool:
	var id := String(level_id)

	if not _level_order.has(level_id):
		return false

	if time_ms < 0:
		return false

	var progress: Dictionary = _data["progress"]
	var completed: Array = progress["completed_levels"]
	var unlocked: Array = progress["unlocked_levels"]
	var best_times: Dictionary = progress["best_times"]

	if not completed.has(id):
		completed.append(id)

	# Menor tempo é sempre o melhor recorde.
	if not best_times.has(id) or time_ms < int(best_times[id]):
		best_times[id] = time_ms

	# Libera a próxima fase conforme a ordem oficial.
	var current_index := _level_order.find(level_id)
	var next_index := current_index + 1

	if next_index < _level_order.size():
		var next_id := String(_level_order[next_index])

		if not unlocked.has(next_id):
			unlocked.append(next_id)

	progress["completed_levels"] = completed
	progress["unlocked_levels"] = unlocked
	progress["best_times"] = best_times

	_data["progress"] = progress

	if not save_game():
		return false

	level_completed.emit(level_id)
	return true


func get_best_time(level_id: StringName) -> int:
	var progress: Dictionary = _data.get("progress", {})
	var best_times: Dictionary = progress.get("best_times", {})

	if not best_times.has(String(level_id)):
		return -1

	return int(best_times[String(level_id)])


## Deve ser chamado sempre que o sinal player_impacted ocorrer,
## inclusive quando a tentativa terminar em falha.
func record_player_impact() -> bool:
	var progress: Dictionary = _data["progress"]

	progress["total_impacts"] = int(progress.get("total_impacts", 0)) + 1
	_data["progress"] = progress

	# Sem gravar a cada batida: quem chama salva ao fim da tentativa.
	return true


func get_total_impacts() -> int:
	var progress: Dictionary = _data.get("progress", {})
	return int(progress.get("total_impacts", 0))


# -------------------------------------------------------------------
# CONFIGURAÇÕES
# -------------------------------------------------------------------

func get_setting(setting_name: String, fallback: Variant = null) -> Variant:
	var settings: Dictionary = _data.get("settings", {})
	return settings.get(setting_name, fallback)


func set_setting(setting_name: String, value: Variant) -> bool:
	if not DEFAULT_SETTINGS.has(setting_name):
		return false

	if setting_name == "camera_smoothing":
		if not value is float and not value is int:
			return false
		value = clampf(float(value), 0.0, 1.0)

	elif setting_name == "screen_shake":
		if not value is bool:
			return false

	elif setting_name.begins_with("audio_"):
		if not value is float and not value is int:
			return false
		value = clampf(float(value), 0.0, 1.0)

	var settings: Dictionary = _data["settings"]
	settings[setting_name] = value
	_data["settings"] = settings

	return true


## Persiste as configurações confirmadas pela interface.
func confirm_settings() -> bool:
	return save_game()


## Envia ao motor somente as configurações de câmera, conforme o contrato.
## Áudio permanece disponível para o sistema de áudio.
func apply_settings(target: Object) -> void:
	if not is_instance_valid(target) or not target.has_method("apply_settings"):
		return

	target.apply_settings({
		"camera_smoothing": float(get_setting("camera_smoothing", 0.5)),
		"screen_shake": bool(get_setting("screen_shake", true)),
	})


# -------------------------------------------------------------------
# ACESSO CONTROLADO AOS DADOS
# -------------------------------------------------------------------

func get_save_data() -> Dictionary:
	return _data.duplicate(true)


func is_read_only() -> bool:
	return _read_only


func is_loaded() -> bool:
	return _loaded
