## Cena principal: liga GameAPI, HUD, telas, salvamento e áudio.
extends Node

const SaveManager := preload("res://scripts/systems/save_manager.gd")
const AudioManager := preload("res://scripts/systems/audio_manager.gd")
const SoundBank := preload("res://scripts/core/sound_bank.gd")
const Catalog := preload("res://scripts/levels/level_catalog.gd")
const HUD := preload("res://scenes/ui/game_hud.tscn")
const MainMenu := preload("res://scenes/ui/main_menu.tscn")
const LevelSelect := preload("res://scenes/ui/level_select.tscn")
const SettingsMenu := preload("res://scenes/ui/settings_menu.tscn")
const PauseMenu := preload("res://scenes/ui/pause_menu.tscn")
const ResultScreen := preload("res://scenes/ui/result_screen.tscn")
const Credits := preload("res://scenes/ui/credits.tscn")

var _save: SaveManager
var _audio: AudioManager
var _hud: Control
var _menu: Control
var _click := SoundBank.tone(660.0, 880.0, 0.06, 0.25)
var _bump := SoundBank.tone(160.0, 60.0, 0.12)
var _win := SoundBank.tone(440.0, 1320.0, 0.45)
var _lose := SoundBank.tone(330.0, 70.0, 0.5)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().quit_on_go_back = false
	_save = SaveManager.new()
	add_child(_save)
	_audio = AudioManager.new()
	add_child(_audio)
	_save.set_level_order(GameAPI.get_level_ids())
	_apply_settings()

	var layer := CanvasLayer.new()
	add_child(layer)
	_hud = HUD.instantiate()
	_hud.process_mode = Node.PROCESS_MODE_PAUSABLE
	_hud.visible = false
	layer.add_child(_hud)
	_menu = Control.new()
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_menu)

	_hud.move_changed.connect(GameAPI.set_move_direction)
	_hud.thrust_changed.connect(GameAPI.set_thrust)
	_hud.brake_changed.connect(GameAPI.set_brake)
	_hud.pause_pressed.connect(_pause)
	GameAPI.level_completed.connect(_on_completed)
	GameAPI.level_failed.connect(_on_failed)
	GameAPI.player_impacted.connect(_on_impacted)
	_show_main()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if _save != null:
			_save.save_game()
		_pause()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if GameAPI.get_level_state() == GameAPI.LevelState.PLAYING:
			if GameAPI.is_paused():
				_resume()
			else:
				_pause()
		elif GameAPI.get_level_state() == GameAPI.LevelState.NONE:
			if _menu.get_child_count() > 0 and _menu.get_child(0).has_signal("back_pressed"):
				_show_main()
			else:
				get_tree().quit()
		else:
			_quit_level()


func _clear_screen() -> void:
	for child in _menu.get_children():
		_menu.remove_child(child)
		child.queue_free()


## Troca a tela atual. Os sinais são conectados adiados, pois podem removê-la.
func _open(scene: PackedScene, handlers: Dictionary) -> Control:
	_clear_screen()
	var screen: Control = scene.instantiate()
	_menu.add_child(screen)
	for signal_name in handlers:
		var handler: Callable = handlers[signal_name]
		screen.connect(signal_name, handler, CONNECT_DEFERRED)
		if signal_name != "setting_changed":
			screen.connect(signal_name, _play_click.unbind(1 if signal_name == "level_chosen" else 0))
	return screen


func _play_click() -> void:
	_audio.play_sfx(_click)


func _show_main() -> void:
	_hud.visible = false
	_open(MainMenu, {"play_pressed": _show_levels, "settings_pressed": _show_settings, "credits_pressed": _show_credits})


func _show_levels() -> void:
	var levels: Array[Dictionary] = []
	for id in GameAPI.get_level_ids():
		levels.append({
			"id": id,
			"name": Catalog.find(id)["name"],
			"unlocked": _save.is_level_unlocked(id),
			"completed": _save.is_level_completed(id),
			"best_ms": _save.get_best_time(id),
		})
	_open(LevelSelect, {"level_chosen": _play, "back_pressed": _show_main}).setup(levels)


func _show_settings() -> void:
	var screen := _open(SettingsMenu, {"setting_changed": _set_setting, "back_pressed": _show_main})
	screen.setup(_save.get_save_data()["settings"])


func _show_credits() -> void:
	_open(Credits, {"back_pressed": _show_main})


func _set_setting(key: String, value: Variant) -> void:
	_save.set_setting(key, value)
	_save.confirm_settings()
	_apply_settings()
	_play_click()


func _apply_settings() -> void:
	_save.apply_settings(GameAPI)
	_audio.apply_settings(_save.get_save_data()["settings"])


func _play(level_id: StringName) -> void:
	_clear_screen()
	_hud.release_all_controls()
	GameAPI.load_level(level_id)
	_hud.visible = true


func _pause() -> void:
	if _hud == null or GameAPI.get_level_state() != GameAPI.LevelState.PLAYING or GameAPI.is_paused():
		return
	_hud.release_all_controls()
	GameAPI.set_paused(true)
	_open(PauseMenu, {"resume_pressed": _resume, "restart_pressed": _restart, "quit_pressed": _quit_level})


func _restart() -> void:
	_play(GameAPI.get_current_level_id())


func _resume() -> void:
	_clear_screen()
	GameAPI.set_paused(false)


func _quit_level() -> void:
	_save.save_game()
	GameAPI.unload_level()
	_show_main()


func _on_impacted(speed: float, _surface: StringName) -> void:
	_save.record_player_impact()
	_audio.play_sfx(_bump, linear_to_db(clampf(speed / 100.0, 0.3, 1.0)))


func _on_completed(level_id: StringName, result: Dictionary) -> void:
	_save.complete_level(level_id, result["time_ms"])
	_audio.play_sfx(_win)
	var ids := GameAPI.get_level_ids()
	var next := ids.find(level_id) + 1
	var handlers := {"retry_pressed": _play.bind(level_id), "menu_pressed": _quit_level}
	handlers["next_pressed"] = _play.bind(ids[next]) if next < ids.size() else _show_levels
	_hud.visible = false
	_open(ResultScreen, handlers).setup(true, result["time_ms"], result["impacts"], next < ids.size())


func _on_failed(level_id: StringName, _reason: StringName) -> void:
	_save.save_game()
	_audio.play_sfx(_lose)
	_hud.visible = false
	_open(ResultScreen, {"retry_pressed": _play.bind(level_id), "menu_pressed": _quit_level}).setup(false, 0, 0, false)
