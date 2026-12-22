## Astronauta: movimento com inércia, colisão real e ricochete.
extends CharacterBody2D

signal impacted(speed: float, surface: StringName)

const PlayerInput := preload("res://scripts/player/player_input.gd")
const ZeroG := preload("res://scripts/physics/zero_g_motion.gd")
const SIZE := Vector2(10, 12)

var config: PhysicsConfig = preload("res://resources/physics_default.tres")
var input := PlayerInput.new()
var facing := Vector2.RIGHT
var _thrust_level := 0.0
var _lean := 0.0


func _init() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 1
	collision_mask = 2
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = SIZE
	shape.shape = rectangle
	add_child(shape)


func get_rect() -> Rect2:
	return Rect2(position - SIZE / 2.0, SIZE)


func _physics_process(delta: float) -> void:
	if input.direction != Vector2.ZERO:
		# Gira aos poucos até a direção do direcional.
		facing = Vector2.from_angle(rotate_toward(facing.angle(), input.direction.angle(), config.turn_speed * delta))
	# O propulsor ganha força gradualmente.
	_thrust_level = move_toward(_thrust_level, 1.0 if input.thrust else 0.0, config.thrust_ramp * delta)
	velocity = ZeroG.step(velocity, facing, _thrust_level, input.brake, config, delta)
	_lean = lerpf(_lean, velocity.x / config.max_speed * 0.3, 1.0 - exp(-8.0 * delta))

	var motion := velocity * delta
	# Até três contatos por quadro, para cantos.
	for i in 3:
		var collision := move_and_collide(motion)
		if collision == null:
			break
		var normal := collision.get_normal()
		var speed := -velocity.dot(normal)
		if speed > 0.0:
			velocity += normal * speed * (1.0 + config.bounce)
		if speed >= config.impact_threshold:
			impacted.emit(speed, &"wall")
		motion = collision.get_remainder().slide(normal)
	queue_redraw()


func _draw() -> void:
	var side := -1.0 if facing.x < 0.0 else 1.0
	if _thrust_level > 0.0 and not input.brake:
		var flame := _thrust_level * randf_range(0.85, 1.15)
		draw_circle(-facing * 8.0, 2.8 * flame, Color("ffb03a"), true, -1.0, true)
		draw_circle(-facing * 11.5, 1.8 * flame, Color(1.0, 0.42, 0.23, 0.8), true, -1.0, true)
	draw_set_transform(Vector2.ZERO, _lean)
	_capsule(Rect2(-5.5 if side > 0 else 2.0, -2.5, 3.5, 7), Color("8a93a8"))  # mochila
	_capsule(Rect2(-3.5, -0.5, 7, 6), Color("e8ecf4"))  # tronco
	_capsule(Rect2(-3, 4, 2.5, 3), Color("c5ccda"))
	_capsule(Rect2(0.5, 4, 2.5, 3), Color("c5ccda"))
	draw_circle(Vector2(0, -3), 4.6, Color("e8ecf4"), true, -1.0, true)  # capacete
	draw_circle(Vector2(1.4 * side, -3), 2.6, Color("3ad6ff"), true, -1.0, true)  # visor
	draw_circle(Vector2(1.4 * side + 0.8, -4), 0.8, Color("dcf8ff"), true, -1.0, true)


func _capsule(rect: Rect2, color: Color) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(2)
	box.corner_detail = 6
	draw_style_box(box, rect)
