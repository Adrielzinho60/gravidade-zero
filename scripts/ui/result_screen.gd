extends "res://scripts/ui/ui_screen_base.gd"

signal next_pressed
signal retry_pressed
signal menu_pressed

var _completed := false
var _time_ms := 0
var _impacts := 0
var _has_next := false


func _ready() -> void:
	_build()


func setup(completed: bool, time_ms: int, impacts: int, has_next: bool) -> void:
	_completed = completed
	_time_ms = maxi(0, time_ms)
	_impacts = maxi(0, impacts)
	_has_next = has_next
	_build()


func _build() -> void:
	clear_screen()
	var title := "Fase concluída" if _completed else "Missão encerrada"
	var subtitle := "OBJETIVO ALCANÇADO" if _completed else "TENTE NOVAMENTE"
	var column := make_shell(title, subtitle)
	if _completed:
		add_label(column, "TEMPO %s   •   IMPACTOS %d" % [format_time(_time_ms), _impacts])
	if _completed and _has_next:
		add_button(column, "PRÓXIMA FASE", func(): next_pressed.emit())
	add_button(column, "TENTAR NOVAMENTE", func(): retry_pressed.emit())
	add_button(column, "MENU PRINCIPAL", func(): menu_pressed.emit())
