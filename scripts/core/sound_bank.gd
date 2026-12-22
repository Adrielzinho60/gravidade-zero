## Efeitos sonoros gerados por código (originais, sem arquivos externos).
extends RefCounted

const RATE := 22050


## Tom que desliza de uma frequência a outra, com volume decrescente.
static func tone(from_hz: float, to_hz: float, seconds: float, volume := 0.4) -> AudioStreamWAV:
	var count := int(RATE * seconds)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in count:
		var t := float(i) / count
		phase += TAU * lerpf(from_hz, to_hz, t) / RATE
		var envelope := minf(1.0, i / 200.0) * (1.0 - t)
		data.encode_s16(i * 2, int(sin(phase) * envelope * volume * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream
