## Cena principal: liga GameAPI, HUD, salvamento e os menus.
## Os menus são provisórios, até a interface definitiva em scripts/ui.
extends Node

const SaveManager := preload("res://scripts/systems/save_manager.gd")
const Catalog := preload("res://scripts/levels/level_catalog.gd")
const HUD := preload("res://scenes/ui/game_hud.tscn")

var _save: SaveManager
var _hud: Control
var _menu: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().quit_on_go_back = false
	_save = SaveManager.new()
	add_child(_save)
	_save.set_level_order(GameAPI.get_level_ids())
	_save.apply_settings(GameAPI)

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
			get_tree().quit()
		else:
			_quit_level()


func _screen(title: String) -> VBoxContainer:
	for child in _menu.get_children():
		_menu.remove_child(child)
		child.queue_free()
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.05, 0.1, 0.85)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 180
	box.add_theme_constant_override("separation", 4)
	center.add_child(box)
	_label(box, title, 16)
	return box


func _label(box: Control, text: String, font_size := 10) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	box.add_child(label)


func _button(box: Control, text: String, action: Callable, enabled := true) -> void:
	var button := Button.new()
	button.text = text
	button.disabled = not enabled
	button.custom_minimum_size.y = 24
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 10)
	# Adiado: a ação pode remover o próprio botão.
	button.pressed.connect(action, CONNECT_DEFERRED)
	box.add_child(button)


func _close_menu() -> void:
	for child in _menu.get_children():
		_menu.remove_child(child)
		child.queue_free()


func _show_main() -> void:
	_hud.visible = false
	var box := _screen("GRAVIDADE ZERO")
	_button(box, "Jogar", _show_levels)
	_button(box, "Configurações", _show_settings)


func _show_levels() -> void:
	var box := _screen("Fases")
	var number := 1
	for id in GameAPI.get_level_ids():
		var text := "%d. %s" % [number, Catalog.find(id)["name"]]
		var best := _save.get_best_time(id)
		if best >= 0:
			text += "  (%.1f s)" % (best / 1000.0)
		_button(box, text, _play.bind(id), _save.is_level_unlocked(id))
		number += 1
	_button(box, "Voltar", _show_main)


func _show_settings() -> void:
	var box := _screen("Configurações")
	var shake: bool = _save.get_setting("screen_shake", true)
	var smoothing: float = _save.get_setting("camera_smoothing", 0.5)
	_button(box, "Tremor de tela: %s" % ("sim" if shake else "não"), _set_setting.bind("screen_shake", not shake))
	_button(box, "Suavizar câmera: %d%%" % roundi(smoothing * 100), _set_setting.bind("camera_smoothing", 0.0 if smoothing >= 1.0 else smoothing + 0.5))
	_button(box, "Voltar", _show_main)


func _set_setting(key: String, value: Variant) -> void:
	_save.set_setting(key, value)
	_save.confirm_settings()
	_save.apply_settings(GameAPI)
	_show_settings()


func _play(level_id: StringName) -> void:
	_close_menu()
	_hud.release_all_controls()
	GameAPI.load_level(level_id)
	_hud.visible = true


func _pause() -> void:
	if _hud == null or GameAPI.get_level_state() != GameAPI.LevelState.PLAYING or GameAPI.is_paused():
		return
	_hud.release_all_controls()
	GameAPI.set_paused(true)
	var box := _screen("Pausa")
	_button(box, "Retomar", _resume)
	_button(box, "Reiniciar", _play.bind(GameAPI.get_current_level_id()))
	_button(box, "Sair", _quit_level)


func _resume() -> void:
	_close_menu()
	GameAPI.set_paused(false)


func _quit_level() -> void:
	_save.save_game()
	GameAPI.unload_level()
	_show_main()


func _on_impacted(_speed: float, _surface: StringName) -> void:
	_save.record_player_impact()


func _on_completed(level_id: StringName, result: Dictionary) -> void:
	_save.complete_level(level_id, result["time_ms"])
	_hud.visible = false
	var box := _screen("Fase concluída!")
	_label(box, "Tempo: %.1f s   Batidas: %d" % [result["time_ms"] / 1000.0, result["impacts"]])
	var ids := GameAPI.get_level_ids()
	var next := ids.find(level_id) + 1
	if next < ids.size():
		_button(box, "Próxima fase", _play.bind(ids[next]))
	_button(box, "Repetir", _play.bind(level_id))
	_button(box, "Menu", _quit_level)


func _on_failed(level_id: StringName, _reason: StringName) -> void:
	_save.save_game()
	_hud.visible = false
	var box := _screen("Você tocou num perigo")
	_button(box, "Tentar de novo", _play.bind(level_id))
	_button(box, "Menu", _quit_level)
