# ===== 소리 =====
# 두 가지 소리가 있어요.
#  1) beep(): 소리 파일 없이 코드로 만드는 8비트 '삑' 소리 (버튼, 팡파레 등 아직 파일이 없는 곳)
#  2) play(): sfx/ 폴더의 진짜 녹음 파일(.ogg) (도미노, 말 부서짐, 불, 전기 등)
#  어떤 장면에 어떤 파일을 쓰는지는 아래 SOUNDS 표만 바꾸면 돼요.
class_name Sfx
extends Node

const RATE := 22050
var mute := false
var _cache := {}
var _players := []

# 이름 → 파일. 파일 출처는 sfx/CREDITS.md
const SOUNDS := {
	"domino_land": preload("res://sfx/domino_land.ogg"),   # 도미노가 바닥에 '탁'
	"enemy_hit": preload("res://sfx/enemy_hit.ogg"),       # 말이 맞고 버팀 '쿵'
	"break_pawn": preload("res://sfx/break_pawn.ogg"),     # 폰 부서짐
	"break_bishop": preload("res://sfx/break_bishop.ogg"), # 유리 비숍 깨짐
	"break_knight": preload("res://sfx/break_knight.ogg"), # 쇠 나이트 부서짐
	"break_rook": preload("res://sfx/break_rook.ogg"),     # 얼음 룩 깨짐
	"break_boss": preload("res://sfx/break_boss.ogg"),     # 보스·킹 쓰러짐
	"box_thud": preload("res://sfx/box_thud.ogg"),         # 상자 뚜껑 '쿵' (화면 전환)
	"fire": preload("res://sfx/fire.ogg"),                 # 불 붙음 '화르륵'
	"elec": preload("res://sfx/elec.ogg"),                 # 전기 '지직'
}
# 같은 소리가 너무 촘촘히 겹치면 시끄러우니, 이 시간(ms) 안에는 한 번만
const GAP := {"domino_land": 45, "enemy_hit": 60, "fire": 250, "elec": 250}
var _last := {}
var _spl := []   # 녹음 파일용 플레이어 묶음

func _ready() -> void:
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	# 소리가 한꺼번에 겹쳐도 찢어지지 않게, 전체 소리에 '천장'(리미터)을 달아 둠
	if AudioServer.get_bus_effect_count(0) == 0:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, lim)
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_spl.append(p)

# 녹음 파일 틀기. vol_db=크기(0이 원래, -6이면 절반쯤), pitch=높낮이(1이 원래, 1.2면 조금 높고 빠르게)
func play(name: String, vol_db := 0.0, pitch := 1.0, delay := 0.0) -> void:
	if mute or not SOUNDS.has(name):
		return
	if delay > 0:
		get_tree().create_timer(delay).timeout.connect(play.bind(name, vol_db, pitch, 0.0))
		return
	var now := Time.get_ticks_msec()
	if now - int(_last.get(name, -100000)) < int(GAP.get(name, 0)):
		return
	_last[name] = now
	# 쉬고 있는 플레이어를 쓰고, 다 바쁘면 가장 오래 울린 걸 끊고 씀
	var pick: AudioStreamPlayer = null
	var best := -1.0
	for p in _spl:
		if not p.playing:
			pick = p
			break
		if p.get_playback_position() > best:
			best = p.get_playback_position()
			pick = p
	pick.stream = SOUNDS[name]
	pick.volume_db = vol_db
	pick.pitch_scale = pitch
	pick.play()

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
