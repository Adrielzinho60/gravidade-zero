## Teste do motor e do jogo montado. Uso: godot --headless -s tests/test_game.gd
extends SceneTree

var _failures := 0
var _completed := 0
var _failed := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		printerr("FALHOU: ", what)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _initialize() -> void:
	_run()


## A tela atual cabe na altura de referência (180)?
func _check_fits(main: Node, label: String) -> void:
	var panels: Array = main._menu.find_children("*", "PanelContainer", true, false)
	_check(panels.size() == 1, "%s abre" % label)
	if panels.size() == 1:
		var height: float = panels[0].get_combined_minimum_size().y
		print(label, ": ", height)
		_check(height <= 180.0, "%s cabe na tela (%.0f px)" % [label, height])


## Há caminho do início à saída sem atravessar parede nem perigo?
func _solvable(map: Array) -> bool:
	var queue: Array[Vector2i] = []
	var seen := {}
	for y in map.size():
		if map[y].length() != map[0].length():
			return false
		var x: int = map[y].find("P")
		if x >= 0:
			queue.append(Vector2i(x, y))
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		if map[cell.y][cell.x] == "G":
			return true
		for step in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + step
			if not seen.has(next) and map[next.y][next.x] not in ["#", "^"]:
				seen[next] = true
				queue.append(next)
	return false


func _run() -> void:
	await process_frame
	DirAccess.remove_absolute("user://savegame.json")
	var api: Node = root.get_node("GameAPI")
	var catalog: GDScript = load("res://scripts/levels/level_catalog.gd")
	for level in catalog.LEVELS:
		_check(_solvable(level["map"]), "%s tem caminho até a saída" % level["id"])

	api.level_completed.connect(func(_id, _result): _completed += 1)
	api.level_failed.connect(func(_id, _reason): _failed += 1)
	_check(api.load_level(&"level_001") == OK, "carregar fase")

	# Propulsor contra a parede esquerda, na velocidade máxima.
	api.set_move_direction(Vector2.LEFT)
	api.set_thrust(true)
	var min_x := 1000.0
	for i in 240:
		await physics_frame
		min_x = minf(min_x, api.get_player_snapshot().position.x)
	_check(min_x >= 20.9, "não atravessa a parede (x=%.2f)" % min_x)
	_check(min_x < 24.0, "chega até a parede (x=%.2f)" % min_x)

	api.set_paused(true)
	var held: Vector2 = api.get_player_snapshot().position
	await _frames(10)
	_check(api.get_player_snapshot().position == held, "pausa congela o jogador")
	api.restart_level()
	_check(not api.is_paused(), "reiniciar despausa")

	var level: Node = api.get_child(0)
	var player: Node = level.get_child(1)
	player.position = level.goal_rect.get_center()
	await _frames(5)
	_check(_completed == 1, "saída conclui a fase uma única vez")

	api.load_level(&"level_002")
	level = api.get_child(0)
	player = level.get_child(1)
	player.position = level.hazard_rects[0].get_center()
	await _frames(5)
	_check(_failed == 1, "perigo causa falha uma única vez")
	api.unload_level()
	_check(api.get_player_snapshot() == null, "sair descarrega a fase")

	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(2)
	_check_fits(main, "menu principal")
	main._show_levels()
	await _frames(3)
	_check_fits(main, "fases")
	main._show_settings()
	await _frames(3)
	_check_fits(main, "configurações")
	main._show_credits()
	await _frames(3)
	_check_fits(main, "créditos")
	main._play(&"level_001")
	await _frames(3)
	api.get_child(0).get_child(1).position = api.get_child(0).goal_rect.get_center()
	await _frames(5)
	_check_fits(main, "resultado")
	main._play(&"level_003")
	await _frames(30)
	_check(api.get_level_state() == api.LevelState.PLAYING, "jogo montado inicia a fase")
	main._pause()
	_check(api.is_paused(), "pausa pelo app")
	await _frames(3)
	_check_fits(main, "pausa")
	main._resume()
	main._quit_level()

	if _failures == 0:
		print("TESTES OK")
	quit(1 if _failures > 0 else 0)
