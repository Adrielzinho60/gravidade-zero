## Astronauta: movimento com inércia, colisão real e ricochete.
extends CharacterBody2D

signal impacted(speed: float, surface: StringName)

const PlayerInput := preload("res://scripts/player/player_input.gd")
const ZeroG := preload("res://scripts/physics/zero_g_motion.gd")
const SIZE := Vector2(10, 12)

var config: PhysicsConfig = preload("res://resources/physics_default.tres")
var input := PlayerInput.new()
var facing := Vector2.RIGHT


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
		facing = input.direction.normalized()
	velocity = ZeroG.step(velocity, facing, input.thrust, input.brake, config, delta)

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
	if input.thrust and not input.brake:
		var back := -facing * 8.0
		draw_rect(Rect2(back - Vector2(2, 2), Vector2(4, 4)), Color("ffb03a"))
		draw_rect(Rect2(back - facing * 4.0 - Vector2(1, 1), Vector2(2, 2)), Color("ff6b3a"))
	draw_rect(Rect2(-5 if side > 0 else 2, -3, 3, 7), Color("8a93a8"))  # mochila
	draw_rect(Rect2(-3, 0, 7, 4), Color("e8ecf4"))  # tronco
	draw_rect(Rect2(-3, 4, 2, 2), Color("c5ccda"))
	draw_rect(Rect2(2, 4, 2, 2), Color("c5ccda"))
	draw_rect(Rect2(-4, -6, 9, 6), Color("e8ecf4"))  # capacete
	draw_rect(Rect2(0 if side > 0 else -3, -5, 4, 3), Color("3ad6ff"))  # visor
