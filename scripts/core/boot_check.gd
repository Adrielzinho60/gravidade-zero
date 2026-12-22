## Tela de diagnóstico do projeto-base: confirma no aparelho a arquitetura,
## o desempenho e o multitoque. Será substituída pelo menu principal.
extends Node2D

@onready var _info: Label = $Info
var _touches: Dictionary = {}


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = true
		else:
			_touches.erase(event.index)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_touches.clear()


func _process(_delta: float) -> void:
	_info.text = "Gravidade Zero - teste\nAparelho: %s\nArquitetura: %s\nTela: %s\nFPS: %d\nDedos na tela: %d" % [
		OS.get_model_name(),
		Engine.get_architecture_name(),
		DisplayServer.screen_get_size(),
		Engine.get_frames_per_second(),
		_touches.size(),
	]
