extends Control
## Utilitários visuais compartilhados pelas telas da interface.

const BG := Color("#070d1b")
const PANEL := Color("#101d32")
const PANEL_EDGE := Color("#36b9d8")
const TEXT := Color("#e5f7ff")
const MUTED := Color("#8eafc4")
const CYAN := Color("#39d9f2")
const ORANGE := Color("#ffb454")


func clear_screen() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()


func make_shell(title_text: String, subtitle_text: String = "") -> VBoxContainer:
	var backdrop := ColorRect.new()
	backdrop.color = BG
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(300, 0)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = PANEL
	panel_style.border_color = PANEL_EDGE
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(2)
	panel_style.content_margin_left = 12
	panel_style.content_margin_right = 12
	panel_style.content_margin_top = 8
	panel_style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	panel.add_child(column)

	var title := Label.new()
	title.text = title_text.to_upper()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", CYAN)
	title.add_theme_font_size_override("font_size", 15)
	column.add_child(title)

	if not subtitle_text.is_empty():
		var subtitle := Label.new()
		subtitle.text = subtitle_text
		subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		subtitle.add_theme_color_override("font_color", MUTED)
		subtitle.add_theme_font_size_override("font_size", 9)
		column.add_child(subtitle)

	var line := ColorRect.new()
	line.color = PANEL_EDGE
	line.custom_minimum_size.y = 1
	column.add_child(line)
	return column


func add_label(parent: Control, text_value: String, muted := false) -> Label:
	var label := Label.new()
	label.text = text_value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", MUTED if muted else TEXT)
	label.add_theme_font_size_override("font_size", 10)
	parent.add_child(label)
	return label


func add_button(parent: Control, text_value: String, callback: Callable, disabled := false) -> Button:
	var button := Button.new()
	button.text = text_value
	button.disabled = disabled
	button.custom_minimum_size = Vector2(0, 26)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", 10)

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#172d46")
	normal.border_color = Color("#287d9b")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(1)
	normal.content_margin_left = 5
	normal.content_margin_right = 5
	normal.content_margin_top = 3
	normal.content_margin_bottom = 3

	var hover := normal.duplicate()
	hover.bg_color = Color("#214765")
	hover.border_color = CYAN

	var pressed := normal.duplicate()
	pressed.bg_color = Color("#0c5268")
	pressed.border_color = ORANGE

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", hover)
	button.add_theme_color_override("font_color", TEXT)
	button.add_theme_color_override("font_hover_color", CYAN)
	button.add_theme_color_override("font_disabled_color", MUTED)
	if callback.is_valid():
		button.pressed.connect(callback)
	parent.add_child(button)
	return button


func add_back_button(parent: Control, callback: Callable) -> void:
	add_button(parent, "VOLTAR", callback)


func format_time(milliseconds: int) -> String:
	if milliseconds < 0:
		return "--:--.--"
	var seconds := float(milliseconds) / 1000.0
	return "%02d:%05.2f" % [int(seconds / 60.0), fmod(seconds, 60.0)]
