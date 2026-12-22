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
		draw_circle(star, 0.4 + 0.25 * (i % 3), Color("5b6b99"), true, -1.0, true)
	for wall in _walls:
		draw_rect(wall, Color("2f3855"))
	# Contorno somente nas faces voltadas para o espaço livre.
	var filled := {}
	for wall in _walls:
		filled[Vector2i(wall.position / TILE)] = true
	for cell in filled:
		var origin := Vector2(cell * TILE)
		for side in [
			[Vector2i.UP, Vector2(0, 0), Vector2(TILE, 0)],
			[Vector2i.DOWN, Vector2(0, TILE), Vector2(TILE, TILE)],
			[Vector2i.LEFT, Vector2(0, 0), Vector2(0, TILE)],
			[Vector2i.RIGHT, Vector2(TILE, 0), Vector2(TILE, TILE)],
		]:
			if not filled.has(cell + side[0]):
				draw_line(origin + side[1], origin + side[2], Color("7f8dbb"), 1.5, true)
	for hazard in hazard_rects:
		var center := hazard.get_center()
		var points := PackedVector2Array()
		for i in 16:
			points.append(center + Vector2.from_angle(TAU * i / 16.0) * (7.5 if i % 2 == 0 else 4.0))
		draw_colored_polygon(points, Color("ff4f6d"))
		points.append(points[0])
		draw_polyline(points, Color("ff8a9d"), 0.75, true)
	var goal := goal_rect.get_center()
	draw_circle(goal, 10.0, Color(0.27, 0.9, 0.63, 0.25), true, -1.0, true)
	draw_circle(goal, 7.0, Color("46e6a0"), true, -1.0, true)
	draw_circle(goal, 3.0, Color("dcfff0"), true, -1.0, true)
