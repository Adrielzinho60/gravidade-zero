extends "res://scripts/ui/ui_screen_base.gd"

signal level_chosen(id: StringName)
signal back_pressed

var _levels: Array[Dictionary] = []


func _ready() -> void:
	_build()


func setup(levels: Array[Dictionary]) -> void:
	_levels = levels.duplicate(true)
	_build()


func _build() -> void:
	clear_screen()
	var column := make_shell("Selecionar fase", "ESCOLHA UMA ÁREA DISPONÍVEL")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(270, 84)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 3)
	scroll.add_child(list)

	if _levels.is_empty():
		add_label(list, "Nenhuma fase recebida.", true)
	else:
		for level in _levels:
			var id_value: Variant = level.get("id", &"")
			var level_id := StringName(str(id_value))
			var name := str(level.get("name", "Fase"))
			var unlocked := bool(level.get("unlocked", false))
			var completed := bool(level.get("completed", false))
			var best_ms := int(level.get("best_ms", -1))
			var state := "CONCLUÍDA" if completed else ("DISPONÍVEL" if unlocked else "BLOQUEADA")
			var time_text := "" if best_ms < 0 else "  •  " + format_time(best_ms)
			var button_text := "%s  [%s]%s" % [name, state, time_text]
			add_button(list, button_text, _choose.bind(level_id), not unlocked)

	add_back_button(column, func(): back_pressed.emit())


func _choose(level_id: StringName) -> void:
	level_chosen.emit(level_id)
