extends "res://scripts/ui/ui_screen_base.gd"

signal resume_pressed
signal restart_pressed
signal quit_pressed


func _ready() -> void:
	_build()


func _build() -> void:
	clear_screen()
	var column := make_shell("Jogo pausado", "SISTEMA EM ESPERA")
	add_button(column, "CONTINUAR", func(): resume_pressed.emit())
	add_button(column, "REINICIAR FASE", func(): restart_pressed.emit())
	add_button(column, "SAIR PARA O MENU", func(): quit_pressed.emit())
