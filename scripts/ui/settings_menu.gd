extends "res://scripts/ui/ui_screen_base.gd"

signal setting_changed(key: String, value: Variant)
signal back_pressed

var _settings: Dictionary = {}
var _pending_values: Dictionary = {}


func _ready() -> void:
	_build()


func setup(settings: Dictionary) -> void:
	_settings = settings.duplicate(true)
	_pending_values.clear()
	_build()


func _build() -> void:
	clear_screen()
	var column := make_shell("Configurações", "AJUSTE OS SISTEMAS DA NAVE")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(270, 82)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)

	_add_toggle(list, "Tremor de tela", "screen_shake", true)
	_add_slider(list, "Suavização da câmera", "camera_smoothing", 0.0, 1.0, 0.05)
	_add_slider(list, "Volume geral", "audio_master", 0.0, 1.0, 0.05)
	_add_slider(list, "Música", "audio_music", 0.0, 1.0, 0.05)
	_add_slider(list, "Efeitos sonoros", "audio_sfx", 0.0, 1.0, 0.05)
	add_back_button(column, func(): back_pressed.emit())


func _add_toggle(parent: Control, title: String, key: String, fallback: bool) -> void:
	var toggle := CheckButton.new()
	toggle.text = title
	toggle.button_pressed = bool(_settings.get(key, fallback))
	toggle.custom_minimum_size.y = 26
	toggle.add_theme_font_size_override("font_size", 10)
	toggle.add_theme_color_override("font_color", TEXT)
	toggle.toggled.connect(func(value: bool): setting_changed.emit(key, value))
	parent.add_child(toggle)


func _add_slider(parent: Control, title: String, key: String, minimum: float, maximum: float, step: float) -> void:
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", 1)
	parent.add_child(group)

	var initial := clampf(float(_settings.get(key, 0.5)), minimum, maximum)
	var caption := Label.new()
	caption.text = "%s: %d%%" % [title, roundi(initial * 100.0)]
	caption.add_theme_color_override("font_color", TEXT)
	caption.add_theme_font_size_override("font_size", 9)
	group.add_child(caption)

	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step
	slider.value = initial
	slider.custom_minimum_size = Vector2(0, 26)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.focus_mode = Control.FOCUS_ALL
	group.add_child(slider)

	slider.value_changed.connect(func(value: float):
		_pending_values[key] = value
		caption.text = "%s: %d%%" % [title, roundi(value * 100.0)]
	)
	slider.drag_ended.connect(func(_value_changed: bool):
		if _pending_values.has(key):
			setting_changed.emit(key, float(_pending_values[key]))
			_pending_values.erase(key)
	)
