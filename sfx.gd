# ===== 소리 =====
# 소리 파일 없이, 짧은 '톡', '쾅', 팡파레를 코드로 직접 만들어요 (8비트 게임기처럼).
class_name Sfx
extends Node

const RATE := 22050
var mute := false
var _cache := {}
var _players := []

func _ready() -> void:
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)

# f=시작 높이(Hz), d=길이(초), type=square(네모파)/triangle(세모파), v=크기
func _make(f: float, d: float, type: String, v: float) -> AudioStreamWAV:
	var k := "%d|%.3f|%s|%.3f" % [f, d, type, v]
	if _cache.has(k):
		return _cache[k]
	var n := int(d * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var fr := f * pow(0.5, t / d)          # 소리가 점점 낮아짐
		ph += fr / RATE
		var x := fmod(ph, 1.0)
		var s := (1.0 if x < 0.5 else -1.0) if type == "square" else (4.0 * absf(x - 0.5) - 1.0)
		var g := v * pow(0.001, t / d)          # 소리가 점점 작아짐
		data.encode_s16(i * 2, int(clampf(s * g, -1, 1) * 32000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	_cache[k] = w
	return w

func beep(f: float, d: float, type: String, v: float, delay := 0.0) -> void:
	if mute:
		return
	if delay > 0:
		get_tree().create_timer(delay).timeout.connect(beep.bind(f, d, type, v, 0.0))
		return
	for p in _players:
		if not p.playing:
			p.stream = _make(f, d, type, minf(1.0, v * 3.0))
			p.play()
			return
