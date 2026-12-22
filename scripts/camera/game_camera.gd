## Segue o jogador dentro dos limites da fase.
extends Camera2D

var target: Node2D
var shake_enabled := true
var _shake := 0.0


func setup(follow: Node2D, level_size: Vector2) -> void:
	target = follow
	limit_left = 0
	limit_top = 0
	limit_right = int(level_size.x)
	limit_bottom = int(level_size.y)
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	position = follow.position
	make_current()
	reset_smoothing()


func set_smoothing(amount: float) -> void:
	position_smoothing_enabled = amount > 0.0
	position_smoothing_speed = lerpf(20.0, 4.0, clampf(amount, 0.0, 1.0))


func shake(strength: float) -> void:
	if shake_enabled:
		_shake = minf(strength, 3.0)


func _physics_process(delta: float) -> void:
	if is_instance_valid(target):
		position = target.position
	_shake = move_toward(_shake, 0.0, 12.0 * delta)
	offset = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake)).round()
