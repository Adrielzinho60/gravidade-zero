## Monta uma fase a partir do mapa: paredes sólidas, perigos e saída.
extends Node2D

const TILE := 16

var start_position := Vector2.ZERO
var goal_rect := Rect2()
var hazard_rects: Array[Rect2] = []
var pixel_size := Vector2.ZERO
var _walls: Array[Rect2] = []


func build(map: Array) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	add_child(body)
	pixel_size = Vector2(map[0].length(), map.size()) * TILE

	for row in map.size():
		for column in map[row].length():
			var cell := Rect2(column * TILE, row * TILE, TILE, TILE)
			match map[row][column]:
				"#":
					_walls.append(cell)
					var shape := CollisionShape2D.new()
					var rectangle := RectangleShape2D.new()
					rectangle.size = cell.size
					shape.shape = rectangle
					shape.position = cell.get_center()
					body.add_child(shape)
				"^":
					hazard_rects.append(cell.grow(-3))
				"P":
					start_position = cell.get_center()
				"G":
					goal_rect = cell.grow(2)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, pixel_size), Color("0b1020"))
	for i in int(pixel_size.x * pixel_size.y / 900.0):
		var star := Vector2((i * 73 + 29) % int(pixel_size.x), (i * 151 + 61) % int(pixel_size.y))
		draw_rect(Rect2(star, Vector2.ONE), Color("5b6b99"))
	for wall in _walls:
		draw_rect(wall, Color("4a5578"))
		draw_rect(wall.grow(-2), Color("2f3855"))
		draw_rect(Rect2(wall.position, Vector2(TILE, 1)), Color("8894bd"))
	for hazard in hazard_rects:
		var cell := hazard.grow(3)
		draw_rect(cell.grow(-4), Color("ff4f6d"))
		for offset in [Vector2(7, 1), Vector2(7, 13), Vector2(1, 7), Vector2(13, 7)]:
			draw_rect(Rect2(cell.position + offset, Vector2(2, 2)), Color("ff8a9d"))
	draw_rect(goal_rect, Color("1f7a55"))
	draw_rect(goal_rect.grow(-3), Color("46e6a0"))
	draw_rect(goal_rect.grow(-7), Color("dcfff0"))
