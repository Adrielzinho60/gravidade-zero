## Autoload "GameAPI": único ponto de contato entre a interface e o motor.
extends Node

enum LevelState { NONE, LOADING, PLAYING, COMPLETED, FAILED }
enum PlayerState { DRIFTING, THRUSTING, BRAKING, DISABLED }

signal level_state_changed(state: LevelState)
signal level_load_failed(level_id: StringName, error: Error)
signal level_completed(level_id: StringName, result: Dictionary)
signal level_failed(level_id: StringName, reason: StringName)
signal player_state_changed(state: PlayerState)
signal player_impacted(speed: float, surface: StringName)
signal pause_changed(paused: bool)

const Catalog := preload("res://scripts/levels/level_catalog.gd")
const Level := preload("res://scripts/levels/level.gd")
const Player := preload("res://scripts/player/player.gd")
const GameCamera := preload("res://scripts/camera/game_camera.gd")

var _state := LevelState.NONE
var _player_state := PlayerState.DISABLED
var _level_id: StringName = &""
var _level: Level
var _player: Player
var _camera: GameCamera
var _ticks := 0
var _impacts := 0
var _smoothing := 0.5
var _shake := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Roda depois do jogador para avaliar saída e perigos.
	process_physics_priority = 10


func load_level(level_id: StringName) -> Error:
	var data: Dictionary = Catalog.find(level_id)
	if data.is_empty():
		level_load_failed.emit(level_id, ERR_DOES_NOT_EXIST)
		return ERR_DOES_NOT_EXIST
	_remove_level()
	set_paused(false)
	_set_level_state(LevelState.LOADING)
	_level_id = level_id
	_ticks = 0
	_impacts = 0

	_level = Level.new()
	_level.process_mode = Node.PROCESS_MODE_PAUSABLE
	_level.build(data["map"])
	_player = Player.new()
	_player.position = _level.start_position
	_player.impacted.connect(_on_impacted)
	_level.add_child(_player)
	_camera = GameCamera.new()
	_level.add_child(_camera)
	add_child(_level)
	_player.reset_physics_interpolation()
	_camera.setup(_player, _level.pixel_size)
	_camera.set_smoothing(_smoothing)
	_camera.shake_enabled = _shake

	_set_level_state(LevelState.PLAYING)
	_set_player_state(PlayerState.DRIFTING)
	return OK


func restart_level() -> Error:
	if _level_id == &"":
		return ERR_UNCONFIGURED
	return load_level(_level_id)


func unload_level() -> void:
	_remove_level()
	set_paused(false)
	_level_id = &""
	_set_level_state(LevelState.NONE)
	_set_player_state(PlayerState.DISABLED)


func get_level_ids() -> Array[StringName]:
	return Catalog.ids()


func get_current_level_id() -> StringName:
	return _level_id


func get_level_state() -> LevelState:
	return _state


func set_move_direction(direction: Vector2) -> void:
	if _accepts_input():
		_player.input.direction = direction.limit_length(1.0)


func set_thrust(active: bool) -> void:
	if _accepts_input():
		_player.input.thrust = active


func set_brake(active: bool) -> void:
	if _accepts_input():
		_player.input.brake = active


func clear_input() -> void:
	if is_instance_valid(_player):
		_player.input.clear()


func get_player_snapshot() -> PlayerSnapshot:
	if not is_instance_valid(_player):
		return null
	var snapshot := PlayerSnapshot.new()
	snapshot.state = _player_state
	snapshot.position = _player.position
	snapshot.velocity = _player.velocity
	snapshot.facing = _player.facing
	return snapshot


func set_paused(paused: bool) -> void:
	if paused and _state != LevelState.PLAYING:
		return
	if get_tree().paused == paused:
		return
	clear_input()
	get_tree().paused = paused
	pause_changed.emit(paused)


func is_paused() -> bool:
	return get_tree().paused


func apply_settings(settings: Dictionary) -> void:
	for key in settings:
		match key:
			"camera_smoothing":
				_smoothing = clampf(float(settings[key]), 0.0, 1.0)
			"screen_shake":
				_shake = bool(settings[key])
			_:
				push_warning("Configuração desconhecida: %s" % key)
	if is_instance_valid(_camera):
		_camera.set_smoothing(_smoothing)
		_camera.shake_enabled = _shake


func _physics_process(_delta: float) -> void:
	if _state != LevelState.PLAYING or get_tree().paused:
		return
	_ticks += 1
	var body := _player.get_rect()
	# O perigo é avaliado antes: no mesmo quadro, a falha prevalece.
	for hazard in _level.hazard_rects:
		if body.intersects(hazard):
			_finish(LevelState.FAILED)
			level_failed.emit(_level_id, &"hazard")
			return
	if body.intersects(_level.goal_rect):
		_finish(LevelState.COMPLETED)
		var time_ms := roundi(_ticks * 1000.0 / Engine.physics_ticks_per_second)
		level_completed.emit(_level_id, {"time_ms": time_ms, "impacts": _impacts})
		return
	if _player.input.brake:
		_set_player_state(PlayerState.BRAKING)
	elif _player.input.thrust:
		_set_player_state(PlayerState.THRUSTING)
	else:
		_set_player_state(PlayerState.DRIFTING)


func _accepts_input() -> bool:
	return _state == LevelState.PLAYING and not get_tree().paused


func _finish(state: LevelState) -> void:
	clear_input()
	_player.set_physics_process(false)
	_set_player_state(PlayerState.DISABLED)
	_set_level_state(state)


func _remove_level() -> void:
	if is_instance_valid(_level):
		remove_child(_level)
		_level.queue_free()
	_level = null
	_player = null
	_camera = null


func _on_impacted(speed: float, surface: StringName) -> void:
	_impacts += 1
	_camera.shake(speed / 40.0)
	player_impacted.emit(speed, surface)


func _set_level_state(state: LevelState) -> void:
	if state != _state:
		_state = state
		level_state_changed.emit(state)


func _set_player_state(state: PlayerState) -> void:
	if state != _player_state:
		_player_state = state
		player_state_changed.emit(state)
