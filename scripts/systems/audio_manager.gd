extends Node
## Gerenciador central de áudio de Gravidade Zero.
## Independente do GameAPI e dos arquivos de áudio do projeto.

signal music_changed(stream: AudioStream)
signal music_stopped
signal settings_applied

const BUS_MASTER := "Master"
const BUS_MUSIC := "Music"
const BUS_SFX := "SFX"

const DEFAULT_MASTER_VOLUME := 1.0
const DEFAULT_MUSIC_VOLUME := 0.8
const DEFAULT_SFX_VOLUME := 1.0

const SFX_POOL_SIZE := 8
const MIN_VOLUME_DB := -80.0

var _music_players: Array[AudioStreamPlayer] = []
var _sfx_players: Array[AudioStreamPlayer] = []

var _active_music_index := 0
var _sfx_index := 0

var _music_tween: Tween
var _stopping := false
var _master_volume := DEFAULT_MASTER_VOLUME
var _music_volume := DEFAULT_MUSIC_VOLUME
var _sfx_volume := DEFAULT_SFX_VOLUME


func _ready() -> void:
	_ensure_bus(BUS_MUSIC)
	_ensure_bus(BUS_SFX)

	_create_music_players()
	_create_sfx_players()

	_apply_bus_volumes()


# -------------------------------------------------------------------
# CONFIGURAÇÃO DOS BARRAMENTOS
# -------------------------------------------------------------------

func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return

	var index := AudioServer.bus_count
	AudioServer.add_bus(index)
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, BUS_MASTER)


func _volume_to_db(value: float) -> float:
	var normalized := clampf(value, 0.0, 1.0)

	if normalized <= 0.0:
		return MIN_VOLUME_DB

	return linear_to_db(normalized)


func _apply_bus_volumes() -> void:
	var master_index := AudioServer.get_bus_index(BUS_MASTER)
	var music_index := AudioServer.get_bus_index(BUS_MUSIC)
	var sfx_index := AudioServer.get_bus_index(BUS_SFX)

	if master_index >= 0:
		AudioServer.set_bus_volume_db(
			master_index,
			_volume_to_db(_master_volume)
		)

	if music_index >= 0:
		AudioServer.set_bus_volume_db(
			music_index,
			_volume_to_db(_music_volume)
		)

	if sfx_index >= 0:
		AudioServer.set_bus_volume_db(
			sfx_index,
			_volume_to_db(_sfx_volume)
		)


# -------------------------------------------------------------------
# CRIAÇÃO DOS PLAYERS
# -------------------------------------------------------------------

func _create_music_players() -> void:
	for index in range(2):
		var player := AudioStreamPlayer.new()
		player.name = "MusicPlayer%d" % index
		player.bus = BUS_MUSIC
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		player.volume_db = MIN_VOLUME_DB

		add_child(player)
		_music_players.append(player)


func _create_sfx_players() -> void:
	for index in range(SFX_POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.name = "SFXPlayer%d" % index
		player.bus = BUS_SFX

		add_child(player)
		_sfx_players.append(player)


# -------------------------------------------------------------------
# MÚSICA
# -------------------------------------------------------------------

## Inicia uma música ou troca a música atual com crossfade.
## fade_seconds define a duração da transição.
func play_music(
	stream: AudioStream,
	fade_seconds: float = 0.5
) -> void:
	if stream == null:
		return

	var duration := maxf(fade_seconds, 0.0)
	var current := _music_players[_active_music_index]

	if current.stream == stream and current.playing:
		if _stopping:
			_resume_current_music(duration)
		return

	_stopping = false

	var next_index := 1 - _active_music_index
	var next_player := _music_players[next_index]

	_kill_music_tween()

	next_player.stop()
	next_player.stream = stream
	next_player.volume_db = MIN_VOLUME_DB
	next_player.play()

	_active_music_index = next_index

	if duration <= 0.0:
		current.stop()
		current.volume_db = MIN_VOLUME_DB
		next_player.volume_db = 0.0
	else:
		_music_tween = _new_music_tween()
		_music_tween.set_parallel(true)

		if current.playing:
			_music_tween.tween_property(
				current,
				"volume_db",
				MIN_VOLUME_DB,
				duration
			)

		_music_tween.tween_property(
			next_player,
			"volume_db",
			0.0,
			duration
		)

		_music_tween.chain().tween_callback(
			_finish_music_transition.bind(current)
		)

	music_changed.emit(stream)


func _finish_music_transition(old_player: AudioStreamPlayer) -> void:
	old_player.stop()
	old_player.stream = null
	old_player.volume_db = MIN_VOLUME_DB


## Para a música atual com transição gradual.
func stop_music(fade_seconds: float = 0.5) -> void:
	var current := _music_players[_active_music_index]

	if not current.playing:
		return

	_kill_music_tween()

	# Um crossfade interrompido não pode deixar a música anterior tocando.
	_finish_music_transition(_music_players[1 - _active_music_index])
	_stopping = true

	var duration := maxf(fade_seconds, 0.0)

	if duration <= 0.0:
		current.stop()
		current.stream = null
		current.volume_db = MIN_VOLUME_DB
		_stopping = false
		music_stopped.emit()
		return

	_music_tween = _new_music_tween()
	_music_tween.tween_property(
		current,
		"volume_db",
		MIN_VOLUME_DB,
		duration
	)
	_music_tween.tween_callback(
		_finish_stopped_music.bind(current)
	)


func _finish_stopped_music(player: AudioStreamPlayer) -> void:
	player.stop()
	player.stream = null
	player.volume_db = MIN_VOLUME_DB
	_stopping = false
	music_stopped.emit()


func _new_music_tween() -> Tween:
	return create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)


func _resume_current_music(duration: float) -> void:
	_kill_music_tween()
	_stopping = false
	var current := _music_players[_active_music_index]

	if duration <= 0.0:
		current.volume_db = 0.0
		return

	_music_tween = _new_music_tween()
	_music_tween.tween_property(current, "volume_db", 0.0, duration)


func _kill_music_tween() -> void:
	if _music_tween != null and _music_tween.is_running():
		_music_tween.kill()

	_music_tween = null


func is_music_playing() -> bool:
	return _music_players[_active_music_index].playing


func get_current_music() -> AudioStream:
	return _music_players[_active_music_index].stream


# -------------------------------------------------------------------
# EFEITOS SONOROS
# -------------------------------------------------------------------

## Reproduz um efeito sonoro.
## Se todos os players estiverem ocupados, reutiliza o próximo do pool.
func play_sfx(
	stream: AudioStream,
	volume_db: float = 0.0,
	pitch_scale: float = 1.0
) -> void:
	if stream == null:
		return

	var player := _get_available_sfx_player()

	player.stop()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = clampf(pitch_scale, 0.1, 4.0)
	player.play()


func _get_available_sfx_player() -> AudioStreamPlayer:
	for player in _sfx_players:
		if not player.playing:
			return player

	var player := _sfx_players[_sfx_index]
	_sfx_index = (_sfx_index + 1) % _sfx_players.size()

	return player


func stop_all_sfx() -> void:
	for player in _sfx_players:
		player.stop()


# -------------------------------------------------------------------
# VOLUMES
# -------------------------------------------------------------------

func set_master_volume(value: float) -> void:
	_master_volume = clampf(value, 0.0, 1.0)
	_apply_bus_volumes()


func set_music_volume(value: float) -> void:
	_music_volume = clampf(value, 0.0, 1.0)
	_apply_bus_volumes()


func set_sfx_volume(value: float) -> void:
	_sfx_volume = clampf(value, 0.0, 1.0)
	_apply_bus_volumes()


func get_master_volume() -> float:
	return _master_volume


func get_music_volume() -> float:
	return _music_volume


func get_sfx_volume() -> float:
	return _sfx_volume


# -------------------------------------------------------------------
# INTEGRAÇÃO COM SAVEMANAGER
# -------------------------------------------------------------------

## Recebe o Dictionary de configurações no formato do SaveManager.
func apply_settings(settings: Dictionary) -> void:
	_master_volume = clampf(
		float(settings.get("audio_master", DEFAULT_MASTER_VOLUME)),
		0.0,
		1.0
	)

	_music_volume = clampf(
		float(settings.get("audio_music", DEFAULT_MUSIC_VOLUME)),
		0.0,
		1.0
	)

	_sfx_volume = clampf(
		float(settings.get("audio_sfx", DEFAULT_SFX_VOLUME)),
		0.0,
		1.0
	)

	_apply_bus_volumes()
	settings_applied.emit()


## Retorna as configurações atuais no formato esperado pelo SaveManager.
func get_settings() -> Dictionary:
	return {
		"audio_master": _master_volume,
		"audio_music": _music_volume,
		"audio_sfx": _sfx_volume
	}


# -------------------------------------------------------------------
# CONTROLE GERAL
# -------------------------------------------------------------------

func stop_all() -> void:
	stop_music(0.0)
	stop_all_sfx()
