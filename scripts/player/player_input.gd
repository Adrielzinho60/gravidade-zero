## Intenção de movimento enviada pela interface.
extends RefCounted

var direction := Vector2.ZERO
var thrust := false
var brake := false


func clear() -> void:
	direction = Vector2.ZERO
	thrust = false
	brake = false
