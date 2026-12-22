extends "res://scripts/ui/ui_screen_base.gd"

signal back_pressed


func _ready() -> void:
	_build()


func _build() -> void:
	clear_screen()
	var column := make_shell("Créditos", "GRAVIDADE ZERO // EQUIPE")
	add_label(column, "Desenvolvimento", true)
	add_label(column, "Projeto independente")
	add_label(column, "Engine: Godot 4")
	add_label(column, "Áudio e recursos: licenças listadas no projeto", true)
	add_button(column, "VOLTAR", func(): back_pressed.emit())
