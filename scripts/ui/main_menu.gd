extends "res://scripts/ui/ui_screen_base.gd"

signal play_pressed
signal settings_pressed
signal credits_pressed


func _ready() -> void:
	_build()


func _build() -> void:
	clear_screen()
	var column := make_shell("Gravidade Zero", "SISTEMA DE NAVEGAÇÃO // SETOR 01")
	add_label(column, "UMA MISSÃO. ZERO GRAVIDADE.", true)
	add_button(column, "INICIAR MISSÃO", func(): play_pressed.emit())
	add_button(column, "CONFIGURAÇÕES", func(): settings_pressed.emit())
	add_button(column, "CRÉDITOS", func(): credits_pressed.emit())
	add_label(column, "TOQUE PARA CONTINUAR", true)
