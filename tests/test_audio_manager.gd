## Teste de regressão do AudioManager. Uso: godot --headless -s tests/test_audio_manager.gd
extends SceneTree

var _failures := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		printerr("FALHOU: ", what)


func _silence() -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	var data := PackedByteArray()
	data.resize(44100 * 10)
	stream.data = data
	return stream


func _playing(audio: Node) -> int:
	var total := 0
	for child in audio.get_children():
		if child.name.begins_with("MusicPlayer") and child.playing:
			total += 1
	return total


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var audio: Node = load("res://scripts/systems/audio_manager.gd").new()
	root.add_child(audio)
	await process_frame
	var a := _silence()
	var b := _silence()

	audio.play_music(a, 0.0)
	audio.play_music(b, 5.0)
	audio.stop_music(0.0)
	await _wait(0.2)
	_check(_playing(audio) == 0, "parar durante o crossfade silencia as duas músicas")

	audio.play_music(a, 0.0)
	audio.stop_music(0.2)
	audio.play_music(a, 0.2)
	await _wait(0.6)
	_check(_playing(audio) == 1, "retomar a mesma música durante o fade de saída")

	paused = true
	audio.play_music(b, 0.2)
	await _wait(0.6)
	_check(audio.get_current_music() == b and _playing(audio) == 1, "música troca com o jogo pausado")
	paused = false

	audio.apply_settings({"audio_music": 0.0})
	var bus := AudioServer.get_bus_index("Music")
	_check(AudioServer.get_bus_volume_db(bus) <= -79.0, "volume zero silencia o barramento")

	audio.stop_all()
	if _failures == 0:
		print("TESTES OK")
	quit(1 if _failures > 0 else 0)
