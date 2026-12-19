# ===== 게임 규칙 (화면과 상관없는 순수한 계산) =====
# 브라우저 시제품의 규칙을 그대로 옮겼어요.
#  - 데이터 표: 속성, 도미노 종류, 적, 스테이지, 테마
#  - Sim: 도미노 연쇄를 처음부터 끝까지 계산 (실제 플레이, 미리보기, 맵 검사에 모두 씀)
#  - Gen: 정답 배치를 먼저 깔고 그 연쇄가 닿는 곳에 적을 놓아 맵을 만듦
class_name Rules
extends RefCounted

# 방향 번호: 0=오른쪽, 1=아래(화면 앞쪽), 2=왼쪽, 3=위(화면 안쪽)
const DIRS := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const DIAG := [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
# 도미노 방향 8개 (45도씩, 시계 방향): 0=→ 1=↘ 2=↓ 3=↙ 4=← 5=↖ 6=↑ 7=↗
# 짝수 번호는 동서남북, 홀수 번호는 대각선이에요.
const D8 := [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]

# 속성 이름과 색
const EL := {
	"": {n = "무속성", c = Color("#faf0ce")},
	"fire": {n = "불", c = Color("#ff6b3d")},
	"water": {n = "물", c = Color("#3aa0ff")},
	"elec": {n = "전기", c = Color("#facb42")},
}
# 도미노 종류: n=1칸, big=2칸, split=갈래. h = 도미노 높이(칸 단위)
# 높이가 칸 간격보다 커야 넘어질 때 다음 칸의 도미노에 진짜로 닿아요
const KIND := {
	"n": {n = "1칸", h = 1.4},
	"big": {n = "2칸", h = 2.6},
	"split": {n = "갈래", h = 1.4},
}
# 적: hp 체력, imm 면역 속성, weak 약점 속성, lv 등장 스테이지
const FOES := {
	# pc = 쓰러지는 모양: pawn 폰(맞은 방향 1칸), bishop 비숍(대각 두 칸), knight 나이트(L자 두 칸), rook 룩(직선 끝까지)
	"slime": {n = "폰", hp = 1, imm = "", weak = "", c = Color("#e2a940"), lv = 1, pc = "pawn"},
	"flame": {n = "불 폰", hp = 1, imm = "fire", weak = "water", c = Color("#ff6b3d"), lv = 2, pc = "pawn"},
	"drop": {n = "물 비숍", hp = 1, imm = "water", weak = "elec", c = Color("#3aa0ff"), lv = 2, pc = "bishop"},
	"spark": {n = "전기 폰", hp = 1, imm = "elec", weak = "fire", c = Color("#facb42"), lv = 3, pc = "pawn"},
	"shell": {n = "물 비숍", hp = 2, imm = "water", weak = "elec", c = Color("#a49b98"), lv = 4, pc = "bishop"},
	"iron": {n = "물 나이트", hp = 2, imm = "water", weak = "elec", c = Color("#a49b98"), lv = 6, pc = "knight"},
	"ice": {n = "전기 룩", hp = 2, imm = "elec", weak = "fire", c = Color("#9fe0ff"), lv = 8, pc = "rook"},
	"boss": {n = "킹", hp = 0, imm = "", weak = "", c = Color("#a3827c"), lv = 99},
}
# 스테이지 설정 (가로 화면, 시제품과 같은 크기)
# ch=밀기 칸(연쇄 줄) 수, len=정답 길이, pre=회색 도미노 비율, ball=구슬 확률, th=테마, sp=테마 지형 확률
const STAGES := [
	{W = 7, H = 5, ch = 1, len = [3, 4], rocks = 1, holes = 0, pre = 0.3, th = "normal"},
	{W = 8, H = 6, ch = 1, len = [5, 7], rocks = 2, holes = 1, pre = 0.5, ball = 0.35, th = "normal", door = 0.25},
	{W = 9, H = 6, ch = 1, len = [6, 8], rocks = 3, holes = 1, pre = 0.5, ball = 0.25, th = "pond", sp = 0.6, mir = 0.4},
	{W = 9, H = 7, ch = 2, len = [4, 6], rocks = 3, holes = 2, pre = 0.45, ball = 0.25, th = "pond", sp = 0.6, mir = 0.4, door = 0.2},
	{W = 10, H = 7, ch = 1, len = [8, 11], rocks = 4, holes = 2, pre = 0.5, ball = 0.25, th = "elec", sp = 0.6, mir = 0.4, door = 0.25},
	{W = 10, H = 8, ch = 2, len = [5, 8], rocks = 5, holes = 2, pre = 0.5, ball = 0.25, th = "elec", sp = 0.6, mir = 0.4, door = 0.25},
	{W = 11, H = 8, ch = 2, len = [6, 9], rocks = 5, holes = 3, pre = 0.5, ball = 0.3, th = "lava", sp = 0.6, mir = 0.4, door = 0.25},
	{W = 11, H = 9, ch = 2, len = [7, 10], rocks = 6, holes = 3, pre = 0.5, ball = 0.3, th = "lava", sp = 0.6, mir = 0.4, door = 0.25},
	{W = 11, H = 9, ch = 3, len = [4, 7], rocks = 5, holes = 2, pre = 0.45, boss = true, th = "boss"},
]

# ===== 스테이지 모드: 정해진 맵(씨앗 번호로 항상 같은 맵)과 정해진 가방 =====
# n=이름, hand=가방("n"=1칸 "big"=2칸 "split"=갈래, ":"뒤는 속성), lv=나오는 적 수준, tip=처음 안내
# 테마 고르기 화면에 나오는 순서 (테마마다 판이 따로 있어요)
const THEME_ORDER := ["tutorial", "normal", "pond", "elec", "lava", "mix"]
# foes = 이 판에 나올 수 있는 적 종류 (없으면 lv 기준), boss_lines = 보스로 가는 줄 수(나머지 줄은 졸개),
# bhp_min = 보스 최소 체력, kind = "mid"(중간보스) / "boss"(보스)
const LEVELS := [
	# ----- 튜토리얼과 테마1 노말 (손으로 그린 맵, 기본 블럭 + 문 넘을 땐 2칸) -----
	{n = "첫 연쇄", th = "normal", tm = "tutorial", map = ["......", ".P...p", "......", "......"], hand = ["n", "n", "n", "n"], sol = "1,1,0 2,1,0 3,1,0 4,1,0", tip = "밀기 칸에서 적까지 도미노 줄 세우기"},
	{n = "말 이어 치기", th = "normal", tm = "tutorial", map = ["........", ".P..p...", "....#...", "....#...", "......p."], hand = ["n", "n", "n", "n", "n"], sol = "1,1,7 2,0,0 3,0,1 5,2,1 6,3,2", tip = "쓰러진 폰은 맞은 쪽 1칸을 침"},
	{n = "비숍 갈래", th = "normal", tm = "tutorial", map = [".........", ".......p.", ".........", ".P...b...", ".........", ".......p."], hand = ["n", "n", "n", "n", "n", "n"], sol = "1,3,0 2,3,0 3,3,0 4,3,0 6,2,7 6,4,1", tip = "비숍은 대각선 2칸을 침"},
	{n = "구슬", th = "normal", tm = "tutorial", map = ["..........", ".P.O...p..", ".......#..", "..........", ".........p", ".........."], hand = ["n", "n", "n", "n", "n"], sol = "1,1,0 2,1,0 8,1,1 9,2,2 9,3,2", tip = "구슬은 굴러가서 처음 닿은 것을 침"},
	{n = "나이트", th = "normal", tm = "tutorial", map = ["...........", "........p..", ".P....n....", "........p..", "..........."], hand = ["n", "n", "n", "n", "n"], sol = "1,2,0 2,2,0 3,2,0 4,2,0 5,2,0", tip = "나이트는 L자 2칸을 침, 벽은 못 넘음"},
	{n = "룩 돌진", th = "normal", tm = "tutorial", map = ["............", "...r.....O.p", "............", "..oooooooo..", ".P.........."], hand = ["n", "n", "n", "n"], sol = "1,4,6 1,3,6 1,2,7 2,1,0", tip = "룩은 빈 칸을 미끄러져 처음 닿은 것을 침"},
	{n = "잠긴 방", th = "normal", tm = "tutorial", map = ["....P.....", "..........", "....b.....", "...s......", ".......###", ".......Dp#", ".......###"], hand = ["n", "n", "n", "n", "big"], sol = "4,0,2 4,1,2 5,3,2 5,4,1 6,5,0,b", tip = "버튼은 쳐야 눌림, 열린 문은 2칸 도미노로 넘기"},
	{n = "구르는 열쇠", th = "normal", tm = "tutorial", map = [".....#######", ".P.O..s.D..#", ".....####..#", "..........b.", "............", "........n...", "......p....."], hand = ["n", "n", "n", "n", "n"], sol = "1,1,0 2,1,0 9,1,1 10,2,2 9,4,3", tip = "구슬로 버튼 누르고 열린 문 통과"},
	{n = "열 개의 말", th = "normal", map = [".p.o....o.", ".....P....", "...sb.o...", "#.....#.p.", ".O..D....p", "....b..n..", "...b..b...", "...p....p."], hand = ["n", "n", "n", "n", "n", "big"], sol = "1,5,6 2,6,5 4,3,2,b 5,1,3 5,6,0 7,7,0", tip = "도미노는 적게, 말끼리 쓰러뜨리기"},
	{n = "두 번 넘기", th = "normal", map = ["......b..p", ".#o...b..p", "..O.sb.o.b", ".......Dbo", "o.....#...", ".....#.o.p", "P.......op", "...#..#..."], hand = ["n", "n", "n", "n", "big", "big"], sol = "0,3,7 0,5,6,b 0,6,6 1,2,0 6,3,0,b 9,4,2", tip = "2칸 도미노 두 개의 자리 고르기"},
	{n = "열쇠와 문", th = "normal", map = [".o.#....o.", "p....P....", "......o..#", "..#...#...", "O..o..b...", "b.....b#b.", "#.pD.b.r..", ".....p..sp"], hand = ["n", "n", "n", "n", "n", "n", "big"], sol = "1,6,5 4,6,4,b 5,1,2 5,2,2 5,3,1 7,4,1 8,6,1", tip = "버튼을 누르면 문 열림, 순서 중요"},
	{n = "나이트 무리", th = "normal", map = ["...P.......", "#.b#....o..", "..O.#.#....", "b.......#..", ".n......p..", "#..n...p...", "........r..", "o.....n...."], hand = ["n", "n", "n", "n", "n", "n", "n"], sol = "0,2,2 1,1,3 3,0,3 4,7,0 5,6,0 5,7,0 6,6,7", tip = "나이트가 치는 칸 확인"},
	{n = "흩어진 군대", th = "normal", map = ["....o..b.#..", "p..O........", "..p.b...n..#", "...#n.......", "..........#.", "...p.p...r..", "............", ".PO..s.Db...", "..#......p.."], hand = ["n", "n", "n", "n", "n", "big"], sol = "1,2,5 1,7,0 3,2,4 6,0,3,b 9,3,5 9,6,6", tip = "말 열한 개를 도미노 여섯 개로!"},
	{n = "구멍 너머", th = "normal", map = ["pb..o....p.", ".#b....Ob..", ".........P.", "o.....#r...", "o...on.....", "...##..O.o.", "...........", "...#....o.."], hand = ["n", "n", "n", "n", "n", "big"], sol = "1,2,2 1,3,1 2,4,0 3,4,0,b 9,1,6 9,2,5", tip = "구멍은 2칸 도미노로 넘기"},
	{n = "룩의 미끄럼", th = "normal", map = ["..........s.", "o.o.....D.b.", ".o....n....P", "....r..#....", ".....p......", "...o........", ".p..........", "............", "o.o...pO..n."], hand = ["n", "n", "n", "n", "n", "n", "big"], sol = "11,2,5 4,5,2 4,6,2 4,7,1 5,8,0 7,1,3 9,1,4,b", tip = "룩은 빈 칸 끝까지 미끄러짐"},
	{n = "얽힌 성", th = "normal", map = ["o.......#..p", "#....#.rs.bo", ".....p..o...", "....P....#.D", ".....#.Oo...", "......o....p", "p..O.r.#..#.", "........n...", ".o#........."], hand = ["n", "n", "n", "n", "n", "n", "n", "big"], sol = "10,7,4 11,2,2,b 11,4,2 11,6,3 4,3,7 6,1,0 6,6,4 9,7,4", tip = "길은 하나뿐"},
	{n = "성문지기", th = "normal", kind = "mid", bhp = 2, map = [".obO...n...", ".p.#.......", ".........bo", "P....#.#..b", "......o.n..", "#....O#.p..", "...o..B....", ".o........p"], hand = ["n", "n", "n", "n", "n", "n", "n", "n", "n"], sol = "0,2,7 0,3,6 10,4,3 7,5,3 7,6,4 8,3,2 9,1,2 9,5,4 9,6,1", tip = "중간보스! 두 번 맞아야 쓰러짐, 길은 하나뿐"},
	{n = "성채의 왕", th = "normal", kind = "boss", bhp = 3, map = ["....D........", "...o..B....ps", "...#....bo...", "..b..Ob...#..", "........b.o..", ".............", "..o#.......r.", "....#...#.b..", "....o.....P.o"], hand = ["n", "n", "n", "n", "n", "n", "n", "n", "n", "n", "n", "n", "n", "big"], sol = "6,2,6 7,1,4 7,4,5 8,3,6 9,1,0 9,5,5 9,6,6 10,1,0 10,8,6 1,2,6 1,1,7 2,0,0 3,0,0,b 5,0,1", tip = "보스! 킹은 세 번 맞아야 쓰러짐"},
	# ----- 테마2 연못 · 테마3 공장 · 테마4 용암 · 테마5 종합 (속성 말 포함, 정답이 하나뿐인 판) -----
	{n = "물가", th = "pond", elements = {"7,4": "elec", "9,6": "fire", "10,4": "elec", "9,1": "elec", "2,1": "fire", "0,0": "elec"}, map = ["p....o.....", "..n.....rb.", "p#...#...o.", "~......~P.n", "p~.~~~.b..p", "....o......", "...~.#...b#", "........~#."], hand = ["n", "n", "n", "n", "n", "n:water"], sol = "10,5,6 2,4,4 6,4,4,w 7,5,1 8,3,3 8,6,0", tip = "물 도미노만 물을 건넘"},
	{n = "건너기", th = "pond", elements = {"3,1": "elec", "3,4": "elec", "4,6": "fire", "5,3": "fire", "4,2": "elec", "9,3": "fire", "8,4": "fire", "9,4": "elec"}, map = ["....P.~....", "~..n.......", "....po.o.#.", "....br...p.", ".~.b...#bp.", "....b.~....", "....p....~~", "~.....~...."], hand = ["n", "n", "n", "n", "n", "n:water"], sol = "1,2,2 1,3,1 2,4,0 4,0,3,w 5,5,0 7,5,7", tip = "물 연쇄로 건너편 치기"},
	{n = "젖은 길", th = "pond", elements = {"3,4": "water", "0,7": "elec", "8,6": "elec", "10,7": "fire", "9,0": "fire"}, map = ["...#o~...p.", ".......#...", "...P..~...~", "...p~.....~", "...n.~.....", "...........", "..p...~pn..", "b.........n"], hand = ["n", "n", "n", "n", "n", "n:water", "n:water"], sol = "1,7,4 10,1,5,w 10,4,6 10,5,6 3,2,2 4,6,0 5,6,0,w", tip = "물 도미노 자리 고르기"},
	{n = "불 폰 떼", th = "pond", elements = {"3,2": "water", "7,7": "elec", "10,5": "fire", "9,2": "elec", "7,0": "fire"}, map = [".......p..p", "..P........", "~..n.....n.", "#..........", "......~....", ".....~.~.ob", "..~~..~..b.", "...~...n..b"], hand = ["n", "n", "n", "n", "n", "n:water", "n:water"], sol = "10,4,5 2,1,1 4,4,1,w 5,3,1,w 8,0,4 8,6,0 9,3,6", tip = "불 말은 물에 약함"},
	{n = "연못 한가운데", th = "pond", elements = {"10,1": "fire", "3,6": "fire"}, map = ["#.......~..", ".~.b.....op", "........~..", ".n...b.....", ".....~.....", "p.p.o~.....", "...p.......", "~...pP.#.oo"], hand = ["n", "n", "n", "n", "n", "n", "n", "n:water"], sol = "1,2,2 2,1,3 4,2,5 5,6,6,w 5,7,6 6,2,0 7,2,0 9,2,7", tip = "길은 하나뿐"},
	{n = "작은 섬", th = "pond", elements = {"1,2": "elec", "0,4": "water", "3,4": "water", "1,6": "water", "9,7": "elec", "8,7": "fire", "7,6": "elec"}, map = ["..P~.......", "~.....o....", ".n....~...#", "...........", "n.bp.~.~~..", ".....pb....", ".p..~.op...", "...#....bb."], hand = ["n", "n", "n", "n", "n", "n", "n", "n:water"], sol = "1,1,2 10,5,2 10,6,3 2,0,3 2,5,3 4,4,0,w 6,4,0 9,4,1", tip = "가방을 모두 사용"},
	{n = "깊은 연못", th = "pond", elements = {"1,2": "fire", "0,4": "elec", "3,6": "elec"}, map = ["#..~~.b~..o", "pb.~.......", ".n.#...~...", "~.P....~.#.", "p.b.o......", "..b.~......", ".p.p....~.."], hand = ["n", "n", "n", "n", "n", "n", "n", "n", "n:water"], sol = "2,0,3 2,3,1,w 3,4,1 5,0,4 5,6,0 6,6,7 7,1,5 7,4,6 7,5,6", tip = "적이 많음, 연쇄를 길게"},
	{n = "안개 낀 연못", th = "pond", elements = {"1,1": "fire", "0,0": "elec", "9,1": "elec", "9,5": "elec", "9,6": "elec", "3,3": "elec"}, map = ["p.....~~...", ".b......~p.", ".P..~~.....", ".~.p.......", ".....n~~.b~", "...p.....p.", "#........p.", "......o...."], hand = ["n", "n", "n", "n", "n", "n", "n", "n", "n:water"], sol = "1,2,6,w 10,2,2 10,3,3 2,0,0 3,0,0 4,0,0 5,0,0 8,0,1 8,4,4", tip = "가장 어려운 연못!"},
	{n = "연못지기", th = "pond", kind = "mid", bhp = 2, bweak = "water", elements = {"7,2": "fire", "9,5": "elec", "1,2": "fire", "3,1": "elec", "3,0": "elec"}, map = ["..Bp.o.....", "o..bp.P..#.", ".n.....r...", "..#........", "....~.....#", "r.....~..p.", "...........", "..~~~.~...."], hand = ["n", "n", "n", "n", "n", "n", "n", "n", "n:water"], sol = "0,3,7 0,6,6 1,7,5 5,7,4 6,1,1 7,7,4,w 8,7,4 9,4,2 9,6,3", tip = "중간보스! 물에 맞아야 쓰러짐"},
	{n = "연못의 왕", th = "pond", kind = "boss", bhp = 2, bweak = "water", elements = {"3,4": "fire", "0,3": "fire"}, map = [".........#.", "~~.......~.", ".p...n~~..#", "p..b...~..b", "..#p.o....~", "#B.........", "..p#......P", ".........#."], hand = ["n", "n", "n", "n", "n", "n", "n", "n", "n:water"], sol = "1,4,2 10,5,6,w 10,6,6 2,1,3 2,3,3 3,1,4 3,5,3 8,2,4 9,2,4", tip = "보스! 물에 맞아야 쓰러짐"},
	{n = "첫 전선", th = "elec", under = "2,6,wire 1,5,wire", elements = {"5,6": "fire", "3,2": "fire", "3,0": "fire"}, map = ["...n..##..", "...p##...o", "...p....o.", "...p..#...", "==.....P.o", ".k=......#", "==k=.p.#.o", "...#.....#"], hand = ["n", "n", "n", "n", "n", "n:elec"], sol = "2,5,7 3,4,6 4,6,4 6,6,4 7,4,2,e 7,5,3", tip = "전기는 전선 끝까지 한 번에"},
	{n = "감전", th = "elec", under = "7,5,wire", elements = {"5,2": "fire", "5,0": "fire", "6,2": "fire", "7,5": "water", "7,1": "fire", "0,6": "fire"}, map = ["...#.p.==", "P.n....p=", "#....pb.=", ".........", "..#..#.=.", ".#....=r.", "n....r=..", "...#o#..."], hand = ["n", "n", "n", "n", "n", "n:elec"], sol = "0,1,0,e 1,1,0 4,0,0 4,2,0 6,6,4 7,3,2", tip = "전선 위의 말도 감전"},
	{n = "단단한 나이트", th = "elec", under = "5,0,wire 1,3,wire", elements = {"1,3": "water", "2,2": "water"}, map = [".==.=b=.oo", "==..#.....", ".=r.k.....", "=r....k.r.", "..#..#.op.", "...##..p..", ".........P", "#........."], hand = ["n", "n", "n", "n", "n", "n:elec"], sol = "1,2,0 3,0,4,e 4,0,4 9,4,5 9,5,6 9,6,6", tip = "물 말은 전기에 약함"},
	{n = "넓은 공장", th = "elec", under = "1,5,wire 3,6,wire", elements = {"3,6": "fire", "4,6": "water", "4,7": "water"}, map = [".#...o##.", ".........", "P.......#", "........#", ".=.p...#.", "=n.=.n==.", "=.=nb..=.", "..##p...."], hand = ["n", "n", "n", "n", "n", "n:elec"], sol = "0,2,2 0,3,2 0,4,1,e 3,5,1 5,6,7 6,5,4", tip = "적이 많음, 연쇄를 길게"},
	{n = "끊긴 전선", th = "elec", under = "4,1,wire 10,2,wire", elements = {"6,1": "fire", "9,3": "fire", "10,4": "water", "10,5": "fire"}, map = ["....#.....=", "P.==b=pn..=", "........o.r", ".#.......p=", ".....##.#pp", ".....#....p", "..#.#......", "#.#.......#"], hand = ["n", "n", "n", "n", "n", "n:elec"], sol = "0,1,0,e 1,1,0 10,3,2 5,1,0 9,0,0 9,2,2", tip = "전선 끝 도미노가 넘어짐"},
	{n = "물 나이트 무리", th = "elec", under = "9,1,wire", elements = {"9,1": "water", "8,4": "fire", "6,5": "fire", "0,3": "fire"}, map = [".....#..o.", "......##=p", "..o....#.=", "p......#..", "........n.", ".k...op..n", "...k===..P", ".p...#...."], hand = ["n", "n", "n", "n", "n", "n:elec"], sol = "4,6,4 8,2,6,e 8,3,6 9,2,2 9,3,3 9,6,6", tip = "물 나이트는 전기에 약함"},
	{n = "합선", th = "elec", under = "2,6,wire 3,6,wire", elements = {"5,6": "elec", "4,4": "elec", "2,6": "water", "5,5": "fire", "6,3": "water"}, map = [".p........", "#..n......", "......o..o", ".#....p...", "....r..p..", "...=.n....", ".=nk=bP...", ".#=......."], hand = ["n", "n", "n", "n", "n", "n:elec"], sol = "3,7,4,e 4,2,5 4,5,6 4,6,7 4,7,4 6,6,4", tip = "전기 말은 전기에 끄떡없음"},
	{n = "공장 깊은 곳", th = "elec", under = "9,1,wire", elements = {"2,2": "water", "2,3": "water", "3,2": "water"}, map = ["====.===.=", ".p#.....=k", "..bp......", "..b.#.##..", "op.po....n", "..........", "........#.", ".........P"], hand = ["n", "n", "n", "n", "n", "n", "n", "n:elec"], sol = "0,0,1 4,0,4 5,0,4 8,1,5,e 8,2,6 9,5,6 9,6,6 9,7,6", tip = "가장 어려운 공장!"},
	{n = "번개지기", th = "elec", kind = "mid", bhp = 2, bweak = "elec", under = "2,7,wire 3,6,wire 9,6,wire", elements = {"9,6": "water", "9,4": "fire", "9,2": "fire"}, map = ["..o.......", ".........n", "#....#.#.p", "..........", "P........r", "....=.#..=", "..=B=#..=n", "==r=pk...."], hand = ["n", "n", "n", "n", "n:elec"], sol = "0,4,1,e 1,5,1 3,7,0 7,6,0 9,5,6", tip = "중간보스! 전기에 맞아야 쓰러짐"},
	{n = "전기 군주", th = "elec", kind = "boss", bhp = 2, bweak = "elec", under = "5,6,wire 9,3,wire", elements = {"7,3": "elec", "6,4": "elec", "7,6": "fire", "8,3": "fire", "6,5": "fire"}, map = [".....#....", "##.#......", ".#......P=", "o......prk", "..#...p..=", "....=.p..=", "#...=B=b.."], hand = ["n", "n", "n", "n", "n:elec"], sol = "5,5,3,e 6,6,0 8,2,3 8,5,7 9,2,3", tip = "보스! 전기에 맞아야 쓰러짐"},
	{n = "뜨거운 땅", th = "lava", elements = {"3,1": "fire", "8,5": "water", "7,6": "elec", "9,0": "elec"}, map = ["..P......p", "#.op..^...", "...o..o...", "....%%...i", "...o.r.pp.", "........p.", "....^..pn.", "..^...%%%%"], hand = ["n", "n", "n", "n", "n", "n:fire"], sol = "2,0,1 4,2,1,f 6,3,1 7,5,7 9,4,6 9,6,2", tip = "불 도미노만 용암을 건넘"},
	{n = "장작더미", th = "lava", elements = {"0,5": "water", "6,5": "water", "7,5": "water", "9,4": "elec", "1,2": "water", "3,1": "water", "0,1": "water"}, map = ["o.#^#^....", "p..p.^^.%.", ".b^.^^^.%%", "P...#.....", "..%......b", "p%%.^^pn..", ".........p", "^.......#."], hand = ["n", "n", "n", "n", "n", "n:fire"], sol = "0,3,2 0,4,1,f 1,3,6 1,4,6 2,1,0 3,5,0", tip = "불은 나무를 타고 옆 칸을 침"},
	{n = "전기 룩", th = "lava", elements = {"0,1": "elec", "2,2": "elec"}, map = ["%%.....o..", "b...^.o.P.", "^ip..^....", "........^.", "o...^...^.", "....bp.n..", "....b.%%%p", "...p.p...."], hand = ["n", "n", "n", "n", "n", "n", "n:fire"], sol = "1,1,1 2,0,4 3,0,4 6,3,5 8,1,2,f 8,2,2 8,5,2", tip = "전기 말은 불에 약함"},
	{n = "용암 건너기", th = "lava", elements = {"3,4": "elec", "1,5": "elec", "0,5": "elec", "3,6": "water", "3,5": "elec"}, map = [".o..%.^.P", "..#.%....", "np.^..^..", ".........", "...n..^..", "rb.p.....", "n%.bp....", ".%b.^#..."], hand = ["n", "n", "n", "n", "n", "n", "n:fire"], sol = "2,2,4 3,1,3 4,2,2 4,3,3 5,0,4 7,0,4 8,0,4,f", tip = "불 연쇄로 건너편 치기"},
	{n = "번지는 불", th = "lava", elements = {"3,6": "fire", "5,7": "fire", "11,7": "elec", "9,2": "elec", "8,4": "elec"}, map = ["..^....^...%", ".........^.%", ".........b..", ".....^.^.b.^", "..^...^.p^p.", "....#.......", "#.Pn.....#.p", ".....b.^^^pn"], hand = ["n", "n", "n", "n", "n", "n:fire", "n:fire"], sol = "10,0,0 10,1,3 11,5,2 2,6,0 5,5,7,f 6,7,0,f 8,2,7", tip = "불 말은 불에 끄떡없음"},
	{n = "잿더미", th = "lava", elements = {"1,4": "elec", "1,1": "water", "1,0": "elec"}, map = [".p..^..p..", ".p........", "....^...^#", "......^.^.", ".r..oo....", ".p....#.^P", "...#^.o...", "b%%.^^^.%%"], hand = ["n", "n", "n", "n", "n", "n", "n", "n:fire"], sol = "1,6,6 3,7,4 7,7,4 8,1,5 8,4,6 8,6,6 9,5,2 9,6,2,f", tip = "길은 하나뿐"},
	{n = "화산 입구", th = "lava", elements = {"2,3": "water", "1,1": "water", "0,7": "water"}, map = ["%%%..%%....", ".p%.^......", "b....^.....", "..n....#...", "...^..^....", "...n^.#....", "......^#..o", "p.p...P...#"], hand = ["n", "n", "n", "n", "n", "n", "n", "n:fire"], sol = "0,1,6 1,6,3 3,1,1 4,2,2 4,3,2 4,4,3 5,6,5 6,7,5,f", tip = "적이 많음, 연쇄를 길게"},
	{n = "불바다", th = "lava", elements = {"5,4": "water", "4,5": "elec"}, map = [".........#..", "...n........", "p#...bp....#", "^...pn......", "^...^p....^.", "....p.......", ".........o..", ".bp.^.^^^.P."], hand = ["n", "n", "n", "n", "n", "n", "n", "n", "n:fire"], sol = "0,1,7 0,5,6 0,6,6 1,0,0 10,7,4,f 2,0,1 3,7,4 5,7,4 9,7,4", tip = "가장 어려운 용암!"},
	{n = "화로지기", th = "lava", kind = "mid", bhp = 2, bweak = "fire", elements = {"0,3": "water", "4,0": "water", "8,0": "elec"}, map = ["%%.^p.^ppp", "%.....o...", "%^........", "p^o.......", "...^..o^..", "%%...^....", ".%........", "B%.^^.^^.P"], hand = ["n", "n", "n", "n", "n", "n", "n:fire"], sol = "0,4,6 2,0,0 2,7,4 5,0,0 5,7,4 8,7,4,f 9,7,4", tip = "중간보스! 불에 맞아야 쓰러짐"},
	{n = "용암의 왕", th = "lava", kind = "boss", bhp = 2, bweak = "fire", elements = {"2,2": "elec", "1,0": "elec"}, map = [".p....#..", "B#......P", "..n...o..", "....i^..^", "...n....^", "o#^.^....", "...p..%..", "...%%.%%%"], hand = ["n", "n", "n", "n", "n", "n", "n:fire"], sol = "2,4,2 2,6,1 3,3,3 3,5,6 6,3,4,f 7,2,3 8,1,3", tip = "보스! 불에 맞아야 쓰러짐"},
	{n = "세 속성", th = "boss", tm = "mix", under = "4,0,wire", elements = {"9,6": "fire", "8,6": "water", "9,7": "fire", "3,6": "fire", "2,6": "water", "4,4": "water"}, map = ["#..=n=...o.", "........##.", "#^.%.#.....", ".^.%..~....", "..%%p......", "..........P", ".#bpp...rb.", ".p....o..n."], hand = ["n", "n", "n:elec", "n:elec", "n:fire"], sol = "1,4,7 1,5,6,e 10,5,3,e 2,3,7,f 3,1,7", tip = "속성마다 하는 일이 다름"},
	{n = "번개 길", th = "boss", tm = "mix", under = "2,4,wire 0,0,wire", elements = {"9,3": "elec", "6,6": "fire", "3,7": "water", "0,2": "fire"}, map = ["r=.^.=.....", "=...==....~", "n.=.=.~.~.P", ".~=......r.", ".=r........", "...#.......", "..~...n....", "...n......."], hand = ["n", "n", "n", "n", "n", "n:elec"], sol = "0,3,6 1,4,5,e 1,5,6 1,6,6 10,2,3 4,7,4", tip = "속성 도미노 고르기"},
	{n = "불과 전기", th = "boss", tm = "mix", elements = {"3,3": "elec", "7,2": "water", "5,3": "fire", "6,4": "water", "4,4": "water", "5,5": "water", "3,5": "water"}, map = [".......==", ".~...p~.=", "P......n.", "...r~p~..", "....p.p.~", "^..p.p..~", ".%.~.....", "%%.#....."], hand = ["n", "n", "n", "n", "n", "n:elec"], sol = "0,2,2 0,3,1 1,4,0 2,4,7 6,0,0,e 8,1,3", tip = "불은 번짐, 전기는 한 번에"},
	{n = "얽힌 원소", th = "boss", tm = "mix", elements = {"0,2": "elec", "7,2": "water", "9,3": "elec", "8,4": "water", "10,3": "elec", "10,6": "water"}, map = ["~..%.......", "..%%.^...#.", "bo==...n...", "%..=.....bp", "%..=....rp.", ".o...~..~..", "..oP......p", ".........~#"], hand = ["n", "n", "n", "n", "n", "n:fire"], sol = "1,1,0 1,4,5,f 2,5,5 3,6,5 4,1,0 6,1,1", tip = "어떤 속성을 어디에?"},
	{n = "원소의 길", th = "boss", tm = "mix", under = "10,7,wire", elements = {"10,7": "water", "8,7": "fire", "6,6": "water", "6,5": "water", "6,4": "fire"}, map = ["...oP~k....", "o..........", ".o..^......", "~...^......", "....^~r...~", ".#....p..~.", "....==b...=", ".##.~==.p=r"], hand = ["n", "n", "n", "n", "n:elec", "n:fire"], sol = "4,0,2 4,1,2,f 4,5,2,e 5,7,7 6,7,0 7,7,0", tip = "말마다 약점이 다름"},
	{n = "젖은 전선", th = "boss", tm = "mix", under = "7,3,wire 6,0,wire", elements = {"7,3": "fire", "6,0": "fire"}, map = [".....#r=..", ".....==.k.", ".......==#", ".~....pb.k", ".......=.b", "..........", "o..P.~~~..", ".........~"], hand = ["n", "n", "n", "n", "n:elec", "n:water"], sol = "3,6,7 4,5,7 5,4,7,e 7,0,1 7,2,5 8,2,1,w", tip = "길은 하나뿐"},
	{n = "폭풍 전야", th = "boss", tm = "mix", elements = {"4,3": "elec", "2,2": "elec", "3,5": "water"}, map = ["...%%.^^.%%", "..~b.~....%", "..r.^..o..P", "..o.n......", "...........", "...n..p....", "..~.....~..", "p.p........"], hand = ["n", "n", "n", "n:elec", "n:elec", "n:fire"], sol = "1,6,3,e 10,2,6,f 4,1,2 5,0,4 5,5,0,e 8,0,4", tip = "적이 많음, 연쇄를 길게"},
	{n = "마지막 관문", th = "boss", tm = "mix", under = "9,6,wire", elements = {"6,5": "water", "9,6": "fire", "8,4": "water", "0,0": "elec"}, map = ["n.....~...", "..n~......", "......~...", "~.........", "......P~p.", ".....on#~=", "..~......p", ".....n...="], hand = ["n", "n", "n", "n", "n", "n:elec", "n:water"], sol = "4,1,4 5,1,4 6,4,2,e 7,3,5,w 7,7,0 8,7,0 9,5,5", tip = "가장 어려운 판!"},
	{n = "원소지기", th = "boss", tm = "mix", kind = "mid", bhp = 2, bweak = "water", elements = {"6,1": "fire", "4,5": "fire", "2,6": "elec", "1,3": "fire", "1,2": "elec"}, map = ["~.#ooP..==.", "..~.~.p..=.", ".p.....p.==", "pb........=", "..p...~....", "....n...#..", "..p........", ".B.....~..."], hand = ["n", "n", "n:elec", "n:water", "n:water"], sol = "5,0,0,w 5,5,4 6,0,1,e 7,1,2,w 7,3,3", tip = "중간보스! 물에 맞아야 쓰러짐"},
	{n = "저주받은 왕", th = "boss", tm = "mix", kind = "boss", bhp = 2, bweak = "fire", elements = {"2,0": "elec", "8,3": "water", "7,2": "water", "7,4": "elec", "6,2": "elec", "1,2": "elec"}, map = ["%.p^^^.^.BP", "%.^p.^^..%.", ".p....rb.%.", "..~..~..b%.", ".......p...", ".o.#......o", ".......~..#"], hand = ["n", "n", "n", "n", "n:fire"], sol = "1,0,4 1,1,0 10,0,3,f 6,0,4 7,1,5", tip = "보스! 불에 맞아야 쓰러짐"},
]

const TNAME := {tutorial = "튜토리얼", normal = "노말", pond = "연못", elec = "공장", lava = "용암", mix = "종합", boss = "보스"}
const THE := {pond = "water", elec = "elec", lava = "fire"}     # 테마 속성
const TFOE := {pond = "flame", elec = "iron", lava = "ice"}     # 테마 적
# 장식 지형: 빈 칸에 덩어리로 깔림 [지형, 크기]
const DECOR := {
	pond = [["water", 4], ["water", 3]],
	elec = [["puddle", 3], ["wire", 3]],
	lava = [["lava", 4], ["wood", 2]],
	boss = [["water", 3], ["lava", 3], ["wire", 3]],
}
const DOOR_T := 0.3   # 스위치가 눌리고 문이 열리기까지 걸리는 박자
const LIQ := {water = "water", lava = "fire"}  # 액체 칸: 이 속성 연쇄만 건너감
const NOSTAND := {hole = 1, rock = 1, water = 1, lava = 1, wood = 1, mir = 1, door = 1, sw = 1}  # 버튼 위에도 못 세움  # 세울 수 없는 칸
# 막는 칸 (구슬, 밀려나는 적이 못 지나감)
const WALL := {rock = 1, wood = 1, mir = 1, door = 1}

# 반사벽: m=0 은 "/" 모양, m=1 은 "\" 모양. 똑바로(동서남북) 굴러온 구슬을 90도 꺾어요.
#  대각선으로 오면 막혀요. 도미노 연쇄는 꺾지 않고 바위처럼 막혀요.
static func reflect(v: Vector2i, mt: int):
	if v.x != 0 and v.y != 0:
		return null
	return Vector2i(-v.y, -v.x) if mt == 0 else Vector2i(v.y, v.x)
const THINT := {
	normal = "기본 블럭(흰색 1칸)만 사용, 밀기 칸에 세우고 한 번에 밀기",
	pond = "물칸엔 세우기 불가, 물 연쇄만 물을 건넘, 물에 맞은 적은 1칸 밀림",
	elec = "전기가 전선에 닿으면 이어진 전선 끝까지 한 번에",
	lava = "불이 나무더미에 닿으면 옆으로 번짐, 용암은 불만 건넘",
	boss = "",
}
const RELICS := {
	recycle = {n = "재활용 상자", d = "판이 끝나면 쓰러진 도미노 1개를 돌려받음"},
	fire = {n = "불꽃 심장", d = "불 피해 +1"},
	lucky = {n = "행운 동전", d = "캡슐이 4개 나옴"},
	vital = {n = "튼튼한 몸", d = "최대 체력 +3, 체력 +3"},
	shock = {n = "피뢰침", d = "감전이 대각선까지 퍼짐"},
	coin = {n = "복주머니", d = "판이 끝날 때마다 코인 +1"},
}

# 두 방향 번호(8방향)의 차이: 0=같음, 1=45도, 2=90도 ...
static func dir_diff(a: int, b: int) -> int:
	var x := absi(a - b) % 8
	return mini(x, 8 - x)

# 나이트가 쓰러지며 치는 L자 두 칸 (맞은 방향 v 기준)
#  똑바로 맞으면: 앞으로 2칸 + 양옆 1칸.  대각선으로 맞으면: (2,1)과 (1,2) 두 칸
static func knight_cells(v: Vector2i) -> Array:
	if v.x == 0 or v.y == 0:
		var sd := Vector2i(-v.y, v.x)
		return [v * 2 + sd, v * 2 - sd]
	return [Vector2i(v.x * 2, v.y), Vector2i(v.x, v.y * 2)]

static func R(n: int) -> int:
	return randi() % n if n > 0 else 0

static func pick(a: Array):
	return a[R(a.size())]

static func pname(p: Dictionary) -> String:
	return (EL[p.el].n + " " if p.el != "" else "") + KIND[p.k].n + " 도미노"

# 피해 계산: 약점이면 2, 면역이면 0, 아니면 1. 구멍·물·용암에 빠지면(fall) 무조건 쓰러짐
static func dmg_of(e: Dictionary, el: String, relics: Dictionary) -> int:
	if el == "fall":
		return 999
	if e.type == "?":
		return 1
	var f: Dictionary = FOES.get(e.type, {})
	var imm: String = e.get("imm", f.get("imm", ""))
	var weak: String = e.get("weak", f.get("weak", ""))
	if el != "" and imm == el:
		return 0
	var b := 1 if (el == "fire" and relics.has("fire")) else 0
	if el != "" and weak == el:
		return 2 + b
	return 1 + b


# ===================================================================
# 연쇄 시뮬레이션
#  m = 맵(사전), starts = 처음 밀리는 도미노 번호들
#  결과(out): lines 화살표, hits 적중, fx 효과 글씨, falls 넘어짐, rolls 구슬, moves 밀려남
#  apply=true면 맵에 결과(넘어짐, 적 체력)를 실제로 반영
# ===================================================================
class Sim:
	var m: Dictionary
	var W: int
	var H: int
	var relics: Dictionary
	var dom_at := {}
	var en_at := {}
	var hp := []
	var pos := []
	var balls := {}
	var rolled := {}
	var wet := {}
	var wz := {}
	var fallen := {}
	var q := []
	var cnt := {}
	var zapped := {}
	var burnt := {}
	var mirs := {}          # 반사벽에서 같은 방향으로 두 번 꺾이지 않게 (끝없이 도는 것 방지)
	var press_t := -1.0     # 스위치가 눌린 때 (-1 = 안 눌림)
	var out := {lines = [], hits = [], fx = [], falls = [], rolls = [], moves = [], wobbles = [], efalls = [], maxT = 0.0, press = -1.0}

	func _init(map: Dictionary, rel: Dictionary) -> void:
		m = map
		W = map.W
		H = map.H
		relics = rel
		for i in m.doms.size():
			var d: Dictionary = m.doms[i]
			if not d.get("fell", false):
				dom_at[d.y * W + d.x] = i
		for i in m.balls.size():
			var b: Dictionary = m.balls[i]
			if not b.get("gone", false):
				balls[b.y * W + b.x] = i
		for i in m.enemies.size():
			var e: Dictionary = m.enemies[i]
			hp.append(0)
			pos.append(Vector2i(e.x, e.y))
			if not e.get("dead", false):
				en_at[e.y * W + e.x] = i
				hp[i] = e.get("hp", 999) if e.type == "?" else e.hp

	func inb(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < W and y < H

	# 스위치 누르기: 판의 모든 문이 0.3박자 뒤에 열려요
	func press(k: int, t: float) -> void:
		if press_t >= 0 and press_t <= t:
			return
		press_t = t
		out.press = t
		out.fx.append({x = k % W, y = k / W, t = t, txt = "딸깍!"})
		for i in m.cells.size():
			if m.cells[i].t == "door":
				out.fx.append({x = i % W, y = i / W, t = t + DOOR_T, txt = "덜컹"})
		out.maxT = maxf(out.maxT, t + 1)

	func door_open(t: float) -> bool:
		return press_t >= 0 and press_t + DOOR_T <= t

	func line(x1, y1, x2, y2, el, k, t) -> void:
		out.lines.append({x1 = x1, y1 = y1, x2 = x2, y2 = y2, el = el, k = k, t = t})

	func wet_at(k: int, t: float) -> void:
		if not wet.has(k):
			wet[k] = t

	# 적이 맞음. v = 맞은 방향 (물이면 그 방향으로 1칸 밀려남)
	func hit(e: int, el: String, t: float, v = null) -> void:
		if hp[e] <= 0:
			return
		var o: Dictionary = m.enemies[e]
		if o.has("cyc"):
			var n: int = o.get("hn", 0) + cnt.get(e, 0)
			o = o.duplicate()
			o.weak = o.cyc[n % o.cyc.size()]
			cnt[e] = cnt.get(e, 0) + 1
		var dmg := Rules.dmg_of(o, el, relics)
		hp[e] -= dmg
		out.hits.append({e = e, el = el, t = t, dmg = dmg})
		out.maxT = maxf(out.maxT, t)
		var en: Dictionary = m.enemies[e]
		var boss: bool = en.get("boss", false) or en.type == "boss"
		if hp[e] <= 0 and not boss:
			# 쓰러진 말: 맞은 방향이 있으면 말 모양대로 다음 칸을 쳐서 연쇄를 이어 감
			var vv = null
			if v != null and v != Vector2i.ZERO:
				vv = Vector2i(signi(v.x), signi(v.y))
			out.efalls.append({e = e, t = t, v = vv, mode = "tip", brk = t + 1.25})
			if vv != null:
				piece_fall(e, el, t, vv)
			return
		# 버틴 말이 물에 맞으면 1칸 밀려남 (보스 제외)
		if el == "water" and v != null and not boss:
			knock(e, v, t)

	# 말 종류: 정해진 칸(e.pc) 또는 적 종류표의 pc. 자리표시("?")는 pc가 없으면 폰
	func pc_of(e: int) -> String:
		var o: Dictionary = m.enemies[e]
		if o.has("pc"):
			return o.pc
		return FOES.get(o.type, {}).get("pc", "pawn")

	# 말이 쓰러지며 치는 칸들. v = 맞은 방향(8방향 중 하나)
	# 그 칸에 칠 것(서 있는 도미노, 살아 있는 적, 안 굴러간 구슬)이 있나
	func live_at(x: int, y: int) -> bool:
		if not inb(x, y):
			return false
		var k := y * W + x
		var bl: int = balls.get(k, -1)
		var e: int = en_at.get(k, -1)
		var dd: int = dom_at.get(k, -1)
		return (bl >= 0 and not rolled.has(bl)) or (e >= 0 and hp[e] > 0) or (dd >= 0 and not fallen.has(dd))

	# 막는 칸(판 끝, 바위, 나무, 반사벽, 닫힌 문)인가
	func wall_at(x: int, y: int, t: float) -> bool:
		if not inb(x, y):
			return true
		var c: Dictionary = m.cells[y * W + x]
		return WALL.has(c.t) and not (c.t == "door" and door_open(t))

	# 나이트 L자 길이 막혔나: 긴 쪽으로 두 칸 간 뒤 옆으로 한 칸. 지나는 두 칸이 벽·구멍·액체면 막힘
	func knight_blocked(p: Vector2i, a: Vector2i, t: float) -> bool:
		var step := Vector2i(signi(a.x), 0) if absi(a.x) == 2 else Vector2i(0, signi(a.y))
		for j in [1, 2]:
			var q: Vector2i = p + step * j
			if wall_at(q.x, q.y, t + 0.4):
				return true
			var tt: String = m.cells[q.y * W + q.x].t
			if tt == "hole" or LIQ.has(tt):
				return true
		return false

	# 쓰러진 말: 맞은 방향으로 밀려가 앞의 것에 '쿵' 부딪혀 치고, 튕겨 나며 산산조각
	#  부딪힐 것이 없으면 그 자리에서 넘어지며 부서짐
	#  기록(efalls): mode slide/tip, to = 밀려간 거리(칸), tc = 부딪힌 때, brk = 부서지는 때
	func piece_fall(e: int, el: String, t: float, v: Vector2i) -> void:
		var p: Vector2i = pos[e]
		var hi := D8.find(v)
		var idx: int = out.efalls.size() - 1   # 이 말의 기록 (아래 touch가 다른 말 기록을 더 붙일 수 있어서 미리 잡아 둠)
		var cells := []
		match pc_of(e):
			"pawn":
				cells = [v]
			"bishop":
				cells = [D8[(hi + 1) % 8], D8[(hi + 7) % 8]]
			"knight":
				# 나이트는 벽·구멍·물·용암을 뛰어넘지 못해요: L자 길 중간이 막히면 그 칸은 못 침
				for a in Rules.knight_cells(v):
					if not knight_blocked(p, a, t):
						cells.append(a)
			"rook":
				# 맞은 방향으로 빈 칸을 미끄러져 가다가, 처음 부딪힌 것을 침
				var x := p.x
				var y := p.y
				var T := t
				for j in 20:
					var nx := x + v.x
					var ny := y + v.y
					if wall_at(nx, ny, T + 0.3) or live_at(nx, ny):
						break
					var c: Dictionary = m.cells[ny * W + nx]
					if c.t == "hole" or LIQ.has(c.t):
						break
					x = nx
					y = ny
					T += 0.3
					# 미끄러지며 버튼을 지나가면 눌림
					if c.t == "sw":
						press(ny * W + nx, T)
				var hit_live := live_at(x + v.x, y + v.y)
				var tc := T + 0.3
				if hit_live:
					touch(x, y, x + v.x, y + v.y, el, T, 0.3, false)
				var d := Vector2(x - p.x, y - p.y) + Vector2(v) * (0.42 if hit_live else 0.2)   # 벽 앞이면 덜 파고듦
				out.efalls[idx].merge({mode = "slide", to = d, tc = tc, brk = tc + 0.2}, true)
				out.maxT = maxf(out.maxT, tc + 1.0)
				return
		if (pc_of(e) == "bishop" or pc_of(e) == "knight") and not cells.is_empty():
			# 두 갈래로 치는 말: 반으로 쪼개져 두 조각이 각자 자기 칸으로 밀려가 침
			#  칠 것이 있으면 그 앞에서 부딪히고, 빈 칸이면 그 칸까지 미끄러져 가서 부서짐
			var tc := t + 0.45
			var halves := []
			for a in cells:
				var occ := live_at(p.x + a.x, p.y + a.y) or wall_at(p.x + a.x, p.y + a.y, tc)
				var av := Vector2(a)
				halves.append({to = av * ((av.length() - 0.5) / av.length() if occ else 1.0)})
			for a in cells:
				touch(p.x, p.y, p.x + a.x, p.y + a.y, el, t, 0.45, false)
			if halves.size() == 1:
				halves.append({to = Vector2.ZERO})   # 한쪽이 막힌 나이트: 남은 반쪽은 제자리에서 넘어짐
			out.efalls[idx].merge({mode = "split", halves = halves, tc = tc, brk = tc + 0.2}, true)
			out.maxT = maxf(out.maxT, tc + 1.0)
			return
		var contact := false
		var live := false
		for a in cells:
			if live_at(p.x + a.x, p.y + a.y):
				live = true
			if live_at(p.x + a.x, p.y + a.y) or wall_at(p.x + a.x, p.y + a.y, t + 0.4):
				contact = true
		if live:
			# 밀려가 부딪히는 데 0.4박자, 그 순간 앞 칸들을 침
			for a in cells:
				touch(p.x, p.y, p.x + a.x, p.y + a.y, el, t, 0.4, false, pc_of(e) == "pawn")
			out.efalls[idx].merge({mode = "slide", to = Vector2(v) * 0.42, tc = t + 0.4, brk = t + 0.6}, true)
		elif contact:
			# 앞이 벽뿐이면 벽으로 파고들지 않고 그 자리에서 넘어지며 부서짐
			for a in cells:
				touch(p.x, p.y, p.x + a.x, p.y + a.y, el, t, 0.4, false)
			out.efalls[idx].merge({mode = "tip", brk = t + 1.0}, true)
		else:
			for a in cells:
				touch(p.x, p.y, p.x + a.x, p.y + a.y, el, t, 1.0, false)
			out.efalls[idx].merge({mode = "tip", brk = t + 1.25}, true)
		out.maxT = maxf(out.maxT, t + 1.5)

	func knock(e: int, v: Vector2i, t: float) -> void:
		var p: Vector2i = pos[e]
		var nx := p.x + v.x
		var ny := p.y + v.y
		if not inb(nx, ny):
			return
		var nk := ny * W + nx
		var c: Dictionary = m.cells[nk]
		if WALL.has(c.t):
			return
		out.fx.append({x = p.x, y = p.y, t = t, txt = "철썩!"})
		var o: int = en_at.get(nk, -1)
		if o >= 0 and hp[o] > 0:
			line(p.x, p.y, nx, ny, "water", "go", t)
			hit(o, "water", t + 0.3, v)
			return
		var dd: int = dom_at.get(nk, -1)
		if dd >= 0 and not fallen.has(dd):
			line(p.x, p.y, nx, ny, "water", "go", t)
			wet_at(nk, t + 0.5)
			q.append({d = dd, t = t + 0.5, el = "water", from = v})
			return
		if balls.has(nk):
			var bl: int = balls[nk]
			if not rolled.has(bl):
				roll(bl, v.x, v.y, "water", t + 0.3)
			return
		if en_at.get(p.y * W + p.x, -1) == e:
			en_at.erase(p.y * W + p.x)
		pos[e] = Vector2i(nx, ny)
		out.moves.append({e = e, t = t, x = nx, y = ny})
		if c.t == "sw":
			press(nk, t + 0.4)
		if c.t == "hole" or LIQ.has(c.t):
			out.fx.append({x = nx, y = ny, t = t + 0.3, txt = "치익!" if c.t == "lava" else "퐁당!"})
			hit(e, "fall", t + 0.3)
		else:
			en_at[nk] = e

	# 젖은 길 감전: 이어진(대각선 포함) 젖은 칸 전체 + 그 칸과 바로 옆 적이 전기 피해
	func wet_zap(k0: int, t: float) -> bool:
		if not wet.has(k0) or wz.has(k0):
			return false
		wz[k0] = true
		var net := [k0]
		var done := {}
		var adj: Array = [Vector2i.ZERO] + DIRS
		if relics.has("shock"):
			adj += DIAG
		out.fx.append({x = k0 % W, y = k0 / W, t = t, txt = "감전!"})
		var i := 0
		while i < net.size():
			var k: int = net[i]
			var x := k % W
			var y := k / W
			for a in adj:
				var nx: int = x + a.x
				var ny: int = y + a.y
				if not inb(nx, ny):
					continue
				var e: int = en_at.get(ny * W + nx, -1)
				if e >= 0 and hp[e] > 0 and not done.has(e):
					done[e] = true
					line(x, y, nx, ny, "elec", "shock", t)
					hit(e, "elec", t + 0.5, zap_dir.get(e))
			for a in DIRS + DIAG:
				var nx: int = x + a.x
				var ny: int = y + a.y
				var nk := ny * W + nx
				if inb(nx, ny) and wet.has(nk) and wet[nk] <= t and not wz.has(nk):
					wz[nk] = true
					net.append(nk)
					line(x, y, nx, ny, "elec", "go", t)
			i += 1
		out.maxT = maxf(out.maxT, t + 1)
		return true

	# 구슬: 친 방향으로 일직선으로 굴러가다 처음 부딪힌 것에서 멈춤
	func roll(b: int, vx: int, vy: int, el: String, t0: float) -> void:
		rolled[b] = true
		var bb: Dictionary = m.balls[b]
		balls.erase(bb.y * W + bb.x)
		var x: int = bb.x
		var y: int = bb.y
		var t := t0
		var path := [{x = x, y = y, t = t}]
		for i in 40:
			var nx := x + vx
			var ny := y + vy
			if not inb(nx, ny):
				break
			var k := ny * W + nx
			var c: Dictionary = m.cells[k]
			if c.t == "mir":
				# 반사벽: 벽 칸으로 들어가서 꺾인 방향으로 계속 굴러감
				var nv = Rules.reflect(Vector2i(vx, vy), c.get("m", 0))
				if nv == null or mirs.has(k * 8 + D8.find(nv)):
					break
				mirs[k * 8 + D8.find(nv)] = true
				line(x, y, nx, ny, el, "go", t)
				out.fx.append({x = nx, y = ny, t = t + 0.5, txt = "팅!"})
				x = nx
				y = ny
				t += 0.5
				path.append({x = x, y = y, t = t})
				vx = nv.x
				vy = nv.y
				continue
			if c.t == "door" and door_open(t + 0.5):
				line(x, y, nx, ny, el, "go", t)
				x = nx
				y = ny
				t += 0.5
				path.append({x = x, y = y, t = t})
				continue
			if WALL.has(c.t):
				break
			if c.t == "sw":
				press(k, t + 0.5)
			if c.t == "hole" or LIQ.has(c.t):
				line(x, y, nx, ny, el, "go", t)
				x = nx
				y = ny
				t += 0.5
				path.append({x = x, y = y, t = t, hole = true})
				break
			var e: int = en_at.get(k, -1)
			if e >= 0 and hp[e] > 0:
				line(x, y, nx, ny, el, "go", t)
				# 구슬은 반 박자에 1칸 굴러가니, 0.42칸 앞의 적에 닿는 때는 t+0.21
				hit(e, el, t + 0.21, Vector2i(vx, vy))
				t = bump(path, x, y, vx, vy, t, 0.42)
				break
			var dd: int = dom_at.get(k, -1)
			if dd >= 0 and not fallen.has(dd):
				line(x, y, nx, ny, el, "go", t)
				t = bump(path, x, y, vx, vy, t, 0.3)
				if el == "water":
					wet_at(k, t - 0.3)
				q.append({d = dd, t = t - 0.3, el = el, from = Vector2i(vx, vy)})
				break
			if balls.has(k):
				break
			line(x, y, nx, ny, el, "go", t)
			x = nx
			y = ny
			t += 0.5
			path.append({x = x, y = y, t = t})
		out.rolls.append({b = b, path = path, el = el})
		out.maxT = maxf(out.maxT, t + 0.5)

	# 구슬이 앞의 적·도미노에 '쿵' 부딪히는 움직임: 같은 빠르기로 앞 칸 쪽으로 붙어 맞힌 뒤, 살짝 튕겨 제자리로
	#  돌려주는 값 = 다 돌아온 때
	func bump(path: Array, x: int, y: int, vx: int, vy: int, t: float, reach: float) -> float:
		var th := t + reach * 0.5
		path.append({x = x + vx * reach, y = y + vy * reach, t = th})
		path.append({x = x, y = y, t = th + 0.3})
		return th + 0.3

	# 전기: 전선이나 물웅덩이에 닿으면 이어진 같은 칸 전체에 한꺼번에 퍼짐
	func zap(k0: int, t: float) -> bool:
		var tt: String = m.cells[k0].t
		if (tt != "wire" and tt != "puddle") or zapped.has(k0):
			return false
		var net := [k0]
		zapped[k0] = true
		out.fx.append({x = k0 % W, y = k0 / W, t = t, txt = "찌릿!" if tt == "wire" else "감전!"})
		var i := 0
		while i < net.size():
			var k: int = net[i]
			var x := k % W
			var y := k / W
			var e: int = en_at.get(k, -1)
			if e >= 0 and hp[e] > 0:
				hit(e, "elec", t, zap_dir.get(e))
			if tt == "wire":
				var dd: int = dom_at.get(k, -1)
				if dd >= 0 and not fallen.has(dd):
					q.append({d = dd, t = t, el = "elec", from = null})
			for a in DIRS:
				var nx: int = x + a.x
				var ny: int = y + a.y
				var nk := ny * W + nx
				if inb(nx, ny) and m.cells[nk].t == tt and not zapped.has(nk):
					zapped[nk] = true
					net.append(nk)
					line(x, y, nx, ny, "elec", "go", t)
			i += 1
		out.maxT = maxf(out.maxT, t + 1)
		return true

	# 불: 나무더미에 닿으면 이어진 나무가 0.5박자씩 차례로 타고, 옆 칸(상하좌우)으로 번짐
	func burn(k0: int, t: float) -> void:
		if burnt.has(k0):
			return
		burnt[k0] = true
		var bq := [[k0, t]]
		out.fx.append({x = k0 % W, y = k0 / W, t = t, txt = "화르륵!"})
		var i := 0
		while i < bq.size():
			var k: int = bq[i][0]
			var T: float = bq[i][1]
			var x := k % W
			var y := k / W
			out.maxT = maxf(out.maxT, T + 1)
			for a in DIRS:
				var nx: int = x + a.x
				var ny: int = y + a.y
				if not inb(nx, ny):
					continue
				var nk := ny * W + nx
				if m.cells[nk].t == "wood":
					if not burnt.has(nk):
						burnt[nk] = true
						line(x, y, nx, ny, "fire", "go", T)
						bq.append([nk, T + 0.5])
				else:
					touch(x, y, nx, ny, "fire", T, 0.5, true)
			i += 1

	# (x0,y0)에서 (x,y) 칸을 침. t=치기 시작한 때, dt=닿기까지 걸리는 박자
	# soft=번지는 불처럼 빈 칸엔 선을 안 그림. 막히면 "block"을 돌려줌
	var zap_dir := {}   # 감전 중 "도미노가 직접 친 적 → 맞은 방향"
	func touch(x0: int, y0: int, x: int, y: int, el: String, t: float, dt: float, soft: bool, pawn_hit := false) -> String:
		if not inb(x, y):
			if not soft:
				line(x0, y0, x, y, el, "out", t)
			return "block"
		var k := y * W + x
		var c: Dictionary = m.cells[k]
		var vx := signi(x - x0)
		var vy := signi(y - y0)
		if c.t == "rock":
			if not soft:
				line(x0, y0, x, y, el, "rock", t)
			return "block"
		if c.t == "mir":
			# 반사벽은 구슬만 튕겨요. 도미노 연쇄는 바위처럼 막힘
			if not soft:
				line(x0, y0, x, y, el, "rock", t)
			return "block"
		if c.t == "door":
			# 문: 닫혀 있으면 바위처럼 막음. 열려 있으면 그냥 빈 바닥 (1칸 도미노는 아무것도 못 침,
			#  2칸 도미노는 문 칸 너머 칸까지 닿고, 구슬·룩은 굴러 지나감)
			if soft or not door_open(t + dt):
				if not soft:
					line(x0, y0, x, y, el, "rock", t)
				return "block"
			return ""
		if c.t == "wood":
			if el == "fire":
				line(x0, y0, x, y, el, "go", t)
				burn(k, t + dt)
			elif not soft:
				line(x0, y0, x, y, el, "rock", t)
			return "block"
		if LIQ.has(c.t):
			if el != LIQ[c.t]:
				if not soft:
					line(x0, y0, x, y, el, "rock", t)
				return "block"
			line(x0, y0, x, y, el, "go", t)
			out.fx.append({x = x, y = y, t = t + dt, txt = "첨벙!" if c.t == "water" else "지글!"})
			var x2 := x
			var y2 := y
			var T := t + dt
			while inb(x2 + vx, y2 + vy) and m.cells[(y2 + vy) * W + x2 + vx].t == c.t:
				line(x2, y2, x2 + vx, y2 + vy, el, "go", T)
				x2 += vx
				y2 += vy
				T += 0.4
			touch(x2, y2, x2 + vx, y2 + vy, el, T, dt, false)
			return "block"
		var bl: int = balls.get(k, -1)
		var e: int = en_at.get(k, -1)
		var dd: int = dom_at.get(k, -1)
		var live: bool = (bl >= 0 and not rolled.has(bl)) or (e >= 0 and hp[e] > 0) or (dd >= 0 and not fallen.has(dd))
		if not soft or live:
			line(x0, y0, x, y, el, "go", t)
		if el == "water":
			wet_at(k, t + dt)
		# 빈 스위치 칸에 도미노가 쓰러지면 스위치가 눌림
		if c.t == "sw" and not (dd >= 0 and not fallen.has(dd)) and not (e >= 0 and hp[e] > 0):
			press(k, t + dt)
		var zp := false
		if el == "elec":
			# 도미노가 직접 친 적은 감전으로 쓰러져도 맞은 방향을 기억 (말 모양대로 다음 칸을 치게)
			if e >= 0:
				zap_dir[e] = Vector2i(vx, vy)
			var a := zap(k, t + dt)
			var b := wet_zap(k, t + dt)
			zap_dir.erase(e)
			zp = a or b
		if bl >= 0 and not rolled.has(bl):
			roll(bl, vx, vy, el, t + dt)
			return ""
		if e >= 0 and hp[e] > 0:
			if not zp:
				hit(e, el, t + dt, Vector2i(vx, vy))
			return ""
		if dd >= 0 and not fallen.has(dd):
			q.append({d = dd, t = t + dt, el = el, from = Vector2i(vx, vy), pawn_hit = pawn_hit})
		return ""

	func run(starts: Array, apply: bool) -> Dictionary:
		for s in starts:
			q.append({d = s, t = 0.0, el = "", from = null})
		while q.size() > 0:
			# 가장 먼저 일어나는 일부터 처리 (젖은 칸이 감전보다 먼저 생기도록)
			var bi := 0
			for i in range(1, q.size()):
				if q[i].t < q[bi].t:
					bi = i
			var it: Dictionary = q.pop_at(bi)
			var di: int = it.d
			if fallen.has(di):
				continue
			var d: Dictionary = m.doms[di]
			var t: float = it.t
			# 등을 맞아야 넘어짐: 맞은 방향과 보는 방향 차이가 45도보다 크면(옆면) 흔들리기만 함
			# (전기로 넘어지는 경우는 예외)
			var hit_from = it.from
			var twist := 0
			var fall_dir: int = d.dir
			if hit_from != null and hit_from != Vector2i.ZERO:
				var hi := D8.find(Vector2i(signi(hit_from.x), signi(hit_from.y)))
				# 폰이 고정 일자 패의 반대편 넓은 면을 정면으로 밀면 같은 축을 따라 쓰러진다.
				# 실제 방향은 apply 때만 저장한다. Y자, 옆면, 도미노끼리의 충돌은 기존 규칙 유지.
				if it.get("pawn_hit", false) and d.get("fixed", false) and d.p.k == "n" and hi == (d.dir + 4) % 8:
					fall_dir = hi
				if Rules.dir_diff(hi, fall_dir) > 1:
					out.wobbles.append({d = di, t = t})
					out.fx.append({x = d.x, y = d.y, t = t, txt = "툭"})
					out.maxT = maxf(out.maxT, t + 1)
					continue
				twist = ((hi - fall_dir + 12) % 8) - 4  # -1, 0, 1 → 비스듬히 맞은 쪽
			fallen[di] = true
			var in_el: String = it.el
			var el := in_el
			var own: String = d.p.el
			var shock := false
			if own != "":
				if (in_el == "fire" and own == "water") or (in_el == "water" and own == "fire"):
					el = ""
					out.fx.append({x = d.x, y = d.y, t = t, txt = "증기!"})
				else:
					if in_el == "water" and own == "elec":
						shock = true
						out.fx.append({x = d.x, y = d.y, t = t, txt = "감전!"})
					el = own
			var fall := {d = di, t = t, el = el, dir = fall_dir, twist = twist}
			out.falls.append(fall)
			out.maxT = maxf(out.maxT, t + 1)
			var f: Vector2i = D8[fall.dir]
			# Y자 도미노: 앞에서 양쪽으로 45도씩 벌어진 두 칸
			var fl: Vector2i = D8[(fall.dir + 7) % 8]
			var fr: Vector2i = D8[(fall.dir + 1) % 8]
			if in_el == "water" or el == "water":
				wet_at(d.y * W + d.x, t)
			if shock:
				wet_zap(d.y * W + d.x, t)
			if el == "elec":
				zap(d.y * W + d.x, t + 0.5)
			if d.p.k == "big":
				if touch(d.x, d.y, d.x + f.x, d.y + f.y, el, t, 1, false) != "block":
					touch(d.x, d.y, d.x + 2 * f.x, d.y + 2 * f.y, el, t, 1, false)
			elif d.p.k == "split":
				touch(d.x, d.y, d.x + fr.x, d.y + fr.y, el, t, 1, false)
				touch(d.x, d.y, d.x + fl.x, d.y + fl.y, el, t, 1, false)
			else:
				touch(d.x, d.y, d.x + f.x, d.y + f.y, el, t, 1, false)
		if apply:
			if press_t >= 0:
				m.press_t = press_t
			for r in out.rolls:
				var L: Dictionary = r.path[-1]
				var b: Dictionary = m.balls[r.b]
				b.path = r.path
				b.x = L.x
				b.y = L.y
				if L.get("hole", false):
					b.gone = true
			for fl in out.falls:
				var d: Dictionary = m.doms[fl.d]
				if fl.dir != d.dir:
					d.dir0 = d.dir   # 회색 도미노는 맞은 방향으로 돌아서 넘어짐: 맞기 전까지는 원래 방향으로 그림
				d.dir = fl.dir
				d.fell = true
				d.fallT = fl.t
				d.fallEl = fl.el
				d.twist = fl.get("twist", 0)
			for w in out.wobbles:
				var d: Dictionary = m.doms[w.d]
				if not d.has("wob"):
					d.wob = []
				d.wob.append(w.t)
			for mv in out.moves:
				var e: Dictionary = m.enemies[mv.e]
				if not e.has("path"):
					e.path = [{x = e.x, y = e.y, t = -1.0}]
				e.path.append({x = mv.x, y = mv.y, t = mv.t})
				e.x = mv.x
				e.y = mv.y
			for h in out.hits:
				var e: Dictionary = m.enemies[h.e]
				if not e.has("hits"):
					e.hits = []
				e.hits.append({t = h.t, dmg = h.dmg, el = h.el})
				if e.type == "?":
					continue
				if e.has("cyc"):
					e.hn = e.get("hn", 0) + 1
					e.weak = e.cyc[e.hn % e.cyc.size()]
				e.hp -= h.dmg
				if e.hp <= 0 and not e.get("dead", false):
					e.dead = true
					e.deadT = h.t
			for ef in out.efalls:
				var e: Dictionary = m.enemies[ef.e]
				e.fdir = D8.find(ef.v) if ef.v != null else -1
				e.fmode = ef.mode
				e.brk = ef.brk
				if ef.mode == "slide":
					e.fto = ef.to
					e.ftc = ef.tc
				if ef.mode == "split":
					e.fhalves = ef.halves
					e.ftc = ef.tc
		return out


static func simulate(m: Dictionary, starts: Array, apply: bool, relics: Dictionary) -> Dictionary:
	return Sim.new(m, relics).run(starts, apply)


# ===================================================================
# 맵 만들기: 가방(손패) → 정답 배치 → 그 길목에 적
# ===================================================================
const FIXP := {k = "n", el = "", fixed = true}
const FIXS := {k = "split", el = "", fixed = true}

class Gen:
	var st: int
	var cfg: Dictionary
	var hand: Array
	var relics: Dictionary
	var W: int
	var H: int
	var cells := []
	var balls := []
	var res := {}
	var phs := []
	var boss = null
	var n_mir := 0      # 정답 길에 넣은 반사벽 수
	var sw_line := -1   # 스위치를 넣은 줄 번호
	var n_door := 0
	var n_ball := 0
	var link_pc := {}   # 연쇄 중간에 놓인 말 자리 → 말 모양

	func key(x: int, y: int) -> int:
		return y * W + x

	func inb(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < W and y < H

	func is_free(p: Vector2i) -> bool:
		return inb(p.x, p.y) and not res.has(key(p.x, p.y))

	func isb(p: Vector2i) -> bool:
		return boss != null and p == boss

	func ph(p: Vector2i) -> void:
		res[key(p.x, p.y)] = true
		phs.append(p)

	func rs(p: Vector2i) -> void:
		res[key(p.x, p.y)] = true

	func setc(p: Vector2i, t: String) -> void:
		cells[key(p.x, p.y)].t = t

	# 테마 지형을 정답 길에 끼워 넣기. t=도미노가 칠 칸, f=앞, s=옆
	# 성공하면 {c=다음 위치, d=새 방향}, "stop"이면 그 줄 끝, null이면 실패(보통 길로)
	func themed(t: Vector2i, f: Vector2i, s: Vector2i, i: int, steps: int):
		var th: String = cfg.th
		var end := randf() < 0.3 or i >= steps - 2
		if th == "lava" and randf() < 0.5:
			# 나무더미: 불이 옆으로 번져서 연쇄가 꺾임
			var sg := 1 if randf() < 0.5 else -1
			var n := t + s * sg
			if not is_free(n):
				return null
			setc(t, "wood")
			rs(t)
			var o := t - s * sg
			if is_free(o) and randf() < 0.6:
				ph(o)
			if end:
				ph(n)
				return "stop"
			rs(n)
			return {c = n, d = D8.find(s * sg)}
		if th == "pond" and randf() < 0.55:
			# 물에 밀리는 적: 뒤가 물이면 빠뜨리고, 뒤에 도미노가 있으면 그걸 넘어뜨림
			var z := t + f
			if not is_free(z):
				return null
			ph(t)
			if end or randf() < 0.5:
				setc(z, "water")
				rs(z)
				return "stop"
			rs(z)
			return {c = z}
		if th == "pond" or th == "lava":
			# 물칸/용암칸 건너기
			var L := 1 + Rules.R(3)
			var z := t + f * L
			if not is_free(z) or not run_t(t, f, L, "water" if th == "pond" else "lava"):
				return null
			if end:
				ph(z)
				return "stop"
			rs(z)
			return {c = z}
		if th == "elec":
			# 전선: 끝 칸에 선 것까지 한 번에 전기가 감
			var L := 3 + Rules.R(3)
			if not run_t(t, f, L, "wire"):
				return null
			var z := t + f * (L - 1)
			if end:
				ph(z)
				return "stop"
			return {c = z}
		return null

	# 말을 연쇄 고리로 끼우기. t = 말 자리, d = 말이 맞는 방향
	#  성공: {c = 다음 도미노 자리, hf = 그 도미노가 맞는 방향}, "stop" = 줄 끝, null = 실패
	func link_step(t: Vector2i, d: int, i: int, steps: int):
		var lvl: int = cfg.get("lv", st + 1)
		var pcs := []
		for k in FOES:
			if k != "boss" and FOES[k].lv <= lvl and not (FOES[k].pc in pcs):
				pcs.append(FOES[k].pc)
		var pc: String = Rules.pick(pcs)
		var f: Vector2i = D8[d]
		var end := i >= steps - 2 and randf() < 0.5
		var outs := []   # 말이 칠 칸들
		match pc:
			"pawn":
				outs = [t + f]
			"bishop":
				outs = [t + D8[(d + 1) % 8], t + D8[(d + 7) % 8]]
			"knight":
				for a in Rules.knight_cells(f):
					outs.append(t + a)
			"rook":
				var L := 1 + Rules.R(3)
				for j in range(1, L):
					if not is_free(t + f * j):
						return null
				outs = [t + f * L]
		for o in outs:
			if not is_free(o):
				return null
		if pc == "rook":
			for j in range(1, (outs[0] - t).length() as int):
				rs(t + f * j)
		ph(t)
		link_pc[key(t.x, t.y)] = pc
		if end:
			for o in outs:
				ph(o)
			return "stop"
		var n1: Vector2i = outs[Rules.R(outs.size())]
		for o in outs:
			if o != n1:
				if randf() < 0.6:
					ph(o)
				else:
					rs(o)
		rs(n1)
		var dv := n1 - t
		return {c = n1, hf = D8.find(Vector2i(signi(dv.x), signi(dv.y)))}

	func run_t(t: Vector2i, f: Vector2i, n: int, tt: String) -> bool:
		for j in n:
			if not is_free(t + f * j):
				return false
		for j in n:
			setc(t + f * j, tt)
			rs(t + f * j)
		return true

	# 물웅덩이: 줄 끝에 웅덩이를 깔고 그 위에 적 여럿
	func puddle(t: Vector2i) -> void:
		setc(t, "puddle")
		ph(t)
		var fr := [t]
		var n := 2 + Rules.R(3)
		var got := 0
		while fr.size() > 0 and got < n:
			var a: Vector2i = fr.pop_at(Rules.R(fr.size()))
			var ds := DIRS.duplicate()
			ds.shuffle()
			for dv in ds:
				var b: Vector2i = a + dv
				if got < n and is_free(b):
					setc(b, "puddle")
					got += 1
					if randf() < 0.55:
						ph(b)
					else:
						rs(b)
					fr.append(b)

	func blob(tt: String, n: int) -> void:
		var pool := []
		for k in W * H:
			if not res.has(k):
				pool.append(k)
		if pool.is_empty():
			return
		pool.shuffle()
		var fr := [pool[0]]
		var got := 0
		while fr.size() > 0 and got < n:
			var k: int = fr.pop_at(Rules.R(fr.size()))
			if res.has(k):
				continue
			res[k] = true
			cells[k].t = tt
			got += 1
			var x := k % W
			var y := k / W
			for dv in DIRS:
				if inb(x + dv.x, y + dv.y) and not res.has(key(x + dv.x, y + dv.y)):
					fr.append(key(x + dv.x, y + dv.y))

	func try_gen(strict: bool):
		W = cfg.W
		H = cfg.H
		cells = []
		for i in W * H:
			cells.append({t = "f", push = false})
		var sol := []
		var avail := []
		for i in hand.size():
			# 노말 테마는 기본 블럭(무속성 1칸)만
			if cfg.th == "normal" and (hand[i].k != "n" or hand[i].el != ""):
				continue
			avail.append(i)
		avail.shuffle()
		var te: String = THE.get(cfg.th, "")
		if te != "":
			for j in avail.size():
				if hand[avail[j]].el == te:
					avail.append(avail.pop_at(j))
					break
		var pre: float = cfg.get("pre", 0.0)
		var exact: bool = cfg.get("exact", false)
		boss = Vector2i(W >> 1, H >> 1) if cfg.get("boss", false) else null
		if boss != null:
			rs(boss)
		# 보스판: 앞의 boss_lines 줄만 보스로 가고, 나머지 줄은 졸개를 쳐요
		var nb: int = cfg.get("boss_lines", cfg.ch)
		for ti in cfg.ch:
			var aim = boss if ti < nb else null   # 이 줄이 노리는 보스 (없으면 보통 줄)
			var left: int = cfg.ch - ti - 1
			var max_s: int = avail.size() - left
			var steps: int = cfg.len[0] + Rules.R(cfg.len[1] - cfg.len[0] + 1)
			steps = mini(steps, int(floor(max_s / (1.0 - pre))))
			# 정확히 맞추기(도전 모드 필요 개수): 마지막 줄은 남은 도미노를 다 쓸 때까지 이어 감
			var last_line: bool = exact and ti == cfg.ch - 1
			if last_line:
				steps = 99
			if exact and avail.size() <= left:
				return null   # 남은 줄마다 내 도미노가 하나씩은 있어야 함
			if steps < 1:
				return null
			var sp := Vector2i.ZERO
			var tries := 0
			while true:
				sp = Vector2i(Rules.R(W), Rules.R(H))
				tries += 1
				var bad := not is_free(sp) or (boss != null and absi(sp.x - boss.x) + absi(sp.y - boss.y) < 3)
				if not bad or tries >= 60:
					break
			if not is_free(sp):
				return null
			rs(sp)
			cells[key(sp.x, sp.y)].push = true
			var c := sp
			var d := Rules.R(4) * 2
			var hit_boss := false
			var prev_k := ""
			var cel := ""
			var turn := []
			var i := 0
			var hf := -1   # 이 칸의 도미노가 맞게 될 방향 (-1 = 아무 방향이나: 밀기 칸)
			while i < steps and not hit_boss:
				if last_line and avail.is_empty():
					break   # 마지막 도미노까지 다 놓음
				var fx: bool = i > 0 and prev_k != "split" and pre > 0 and randf() < pre
				if last_line and avail.size() <= 1:
					fx = false   # 마지막 한 개는 내 도미노로 끝냄
				if fx:
					if hf >= 0:
						d = hf
				elif aim != null:
					var o := [0, 1, 2, 3, 4, 5, 6, 7]
					if hf >= 0:
						o = o.filter(func(a): return Rules.dir_diff(a, hf) <= 1)
					o.shuffle()
					var bd := func(a): return maxi(absi(c.x + D8[a].x - boss.x), absi(c.y + D8[a].y - boss.y))
					o.sort_custom(func(a, b): return bd.call(a) < bd.call(b))
					d = o[0] if randf() < 0.8 else o[1]
				elif hf >= 0:
					# 꺾기: 맞는 방향에서 45도까지만 (등을 맞아야 넘어지니까)
					d = hf
					if randf() < 0.45:
						d = (hf + (1 if randf() < 0.5 else 7)) % 8
				var pi := -1
				var p: Dictionary = FIXS if randf() < 0.35 and cfg.th != "normal" else FIXP
				if not fx:
					if avail.is_empty():
						return null
					pi = avail.pop_back()
					p = hand[pi]
				turn.append({x = c.x, y = c.y, pi = pi, dir = d, fixed = fx, fp = p})
				prev_k = p.k
				if p.el != "":
					cel = "" if (cel == "fire" and p.el == "water") or (cel == "water" and p.el == "fire") else p.el
				# 정확히 맞추기 모드: 가려는 칸이 막혔으면 넘어질 수 있는 다른 방향(맞는 방향에서 45도까지)으로 틀어 봄
				#  (줄이 길어지면 벽·맵 끝에 부딪혀 실패하는 일이 많아서)
				if exact and aim == null and not fits(p.k, c, d):
					var alts := [0, 1, 2, 3, 4, 5, 6, 7].filter(func(a): return a != d and (hf < 0 or Rules.dir_diff(a, hf) <= 1))
					alts.shuffle()
					for a in alts:
						if fits(p.k, c, a):
							d = a
							turn[-1].dir = d
							break
				var f: Vector2i = D8[d]
				var s := Vector2i(-f.y, f.x)
				var last := i == steps - 1 or (last_line and avail.is_empty())
				if p.k == "n":
					var t := c + f
					if isb(t):
						hit_boss = true
						break
					if not is_free(t):
						return null
					# 연쇄 중간의 말: 맞아서 쓰러지며 말 모양대로 다음 칸을 침
					if not last and boss == null and randf() < cfg.get("link", 0.3):
						var r2 = link_step(t, d, i, steps)
						if typeof(r2) == TYPE_STRING and r2 == "stop":
							break
						if typeof(r2) == TYPE_DICTIONARY:
							c = r2.c
							hf = r2.hf
							d = hf
							i += 1
							continue
					if not last and aim == null and d % 2 == 0 and cel != "" and THE.get(cfg.th, "") == cel and randf() < cfg.get("sp", 0.0):
						var r = themed(t, f, s, i, steps)
						if typeof(r) == TYPE_STRING and r == "stop":
							break
						if typeof(r) == TYPE_DICTIONARY:
							c = r.c
							hf = d
							if r.has("d") and r.d >= 0:
								d = r.d
								hf = r.d
							i += 1
							continue
					if not last and aim == null and cfg.get("ball", 0.0) > 0 and randf() < cfg.get("ball", 0.0):
						var L := 2 + Rules.R(3)
						var ok := true
						for j in range(1, L + 2):
							if not is_free(t + f * j):
								ok = false
						# 반사벽: 구슬이 굴러가다 비스듬한 벽에 맞고 90도 꺾임
						var mp := Vector2i(-99, -99)
						var nv := f
						var L2 := 0
						if ok and d % 2 == 0 and randf() < cfg.get("mir", 0.0):
							mp = t + f * (L + 1)
							nv = s * (1 if randf() < 0.5 else -1)
							L2 = 1 + Rules.R(3)
							if not is_free(mp):
								mp = Vector2i(-99, -99)
							else:
								for j in range(1, L2 + 2):
									if not is_free(mp + nv * j):
										mp = Vector2i(-99, -99)
										break
							if mp.x == -99:
								nv = f
						if ok:
							balls.append({x = t.x, y = t.y})
							n_ball += 1
							rs(t)
							for j in range(1, L + 1):
								rs(t + f * j)
							# 버튼: 구슬이 굴러 지나가는 칸에 (지나가면 눌려서 문이 열림)
							if sw_line < 0 and aim == null and randf() < cfg.get("door", 0.0):
								setc(t + f * (1 + Rules.R(L)), "sw")
								sw_line = ti
							var z := t + f * (L + 1)
							if mp.x != -99:
								setc(mp, "mir")
								cells[key(mp.x, mp.y)].m = 0 if Rules.reflect(f, 0) == nv else 1
								rs(mp)
								n_mir += 1
								for j in range(1, L2 + 1):
									rs(mp + nv * j)
								z = mp + nv * (L2 + 1)
							if randf() < 0.4 or i >= steps - 2:
								ph(z)
								break
							rs(z)
							c = z
							hf = D8.find(nv)
							d = hf
							i += 1
							continue
					if last:
						if aim != null:
							return null
						if cfg.th == "elec" and cel == "elec" and randf() < 0.7:
							puddle(t)
						else:
							ph(t)
					else:
						rs(t)
						c = t
						hf = d
				elif p.k == "big":
					var a := c + f
					var b := c + f * 2
					if isb(a) or isb(b):
						var o := b if isb(a) else a
						if inb(o.x, o.y):
							if not is_free(o):
								return null
							if randf() < 0.5:
								ph(o)
							else:
								rs(o)
						hit_boss = true
						break
					if not is_free(a) or not is_free(b):
						return null
					if last:
						if aim != null:
							return null
						ph(a)
						ph(b)
					else:
						var r := randf()
						if sw_line == ti and n_door == 0 and d % 2 == 0 and randf() < 0.7:
							# 문: 버튼을 지난 뒤, 2칸 도미노가 열린 문 칸을 넘어 다음 칸을 침
							setc(a, "door")
							rs(a)
							n_door += 1
						elif r < 0.45:
							setc(a, "hole")
							rs(a)
						elif r < 0.75:
							ph(a)
						else:
							rs(a)
						rs(b)
						c = b
						hf = d
				else:
					var b1: Vector2i = c + D8[(d + 1) % 8]
					var b2: Vector2i = c + D8[(d + 7) % 8]
					if isb(b1) or isb(b2):
						var o := b2 if isb(b1) else b1
						if inb(o.x, o.y):
							if not is_free(o):
								return null
							ph(o)
						hit_boss = true
						break
					if not is_free(b1) or not is_free(b2):
						return null
					if last:
						if aim != null:
							return null
						ph(b1)
						ph(b2)
					else:
						var e1 := b1
						var n1 := b2
						if randf() >= 0.5:
							e1 = b2
							n1 = b1
						if randf() < 0.7:
							ph(e1)
						else:
							rs(e1)
						rs(n1)
						hf = D8.find(n1 - c)
						c = n1
				i += 1
			if aim != null and not hit_boss:
				return null
			sol.append(turn)
		# 스위치만 있고 문이 없으면 스위치를 보통 칸으로 되돌림
		if sw_line >= 0 and n_door == 0:
			for c in cells:
				if c.t == "sw":
					c.t = "f"
		# 도전 모드: 정답이 가방 도미노(필요 개수만큼 골라 둔 것)를 하나도 남김없이 써야 함
		if exact:
			var used_e := 0
			for t in sol:
				for x in t:
					if not x.fixed:
						used_e += 1
			if used_e != hand.size():
				return null
		if n_mir < cfg.get("need_mir", 0) or n_door < cfg.get("need_door", 0) or n_ball < cfg.get("need_ball", 0):
			return null
		# 스테이지 모드: 가방의 도미노를 거의 다 써야 하는 맵만 (가방 수 - 1개 이상)
		if (cfg.has("need_mir") or cfg.has("need_door") or cfg.has("tip")) and not cfg.get("loose", false):
			var used := 0
			for t in sol:
				for x in t:
					if not x.fixed:
						used += 1
			if used < hand.size() - 1:
				return null
		var nsol := 0
		for t in sol:
			nsol += t.size()
		if strict and boss == null and nsol < mini(cfg.len[0] * cfg.ch, int(floor(hand.size() / (1.0 - pre)))):
			return null
		# 장식 지형과 장애물 (정답 길은 건드리지 않음)
		for bl in DECOR.get(cfg.th, []):
			blob(bl[0], bl[1] + Rules.R(2))
		var free_cells := []
		for k in W * H:
			if not res.has(k):
				free_cells.append(k)
		free_cells.shuffle()
		var n_rock: int = maxi(1, cfg.rocks - 2) if DECOR.has(cfg.th) else cfg.rocks
		for j in n_rock:
			if free_cells.is_empty():
				break
			cells[free_cells.pop_back()].t = "rock"
		for j in cfg.holes:
			if free_cells.is_empty():
				break
			cells[free_cells.pop_back()].t = "hole"
		# 물에 둘러싸인 정답 자리는 연잎 (연잎 위엔 세울 수 있음)
		for turn in sol:
			for s in turn:
				var k := key(s.x, s.y)
				if cells[k].t == "f" and not cells[k].push:
					var nw := 0
					for dv in DIRS:
						if inb(s.x + dv.x, s.y + dv.y) and cells[key(s.x + dv.x, s.y + dv.y)].t == "water":
							nw += 1
					if nw >= 2:
						cells[k].t = "lily"
		# 정답대로 한 번에 밀어서 확인
		var ens := []
		for p in phs:
			var pe := {x = p.x, y = p.y, type = "?", hits = []}
			if link_pc.has(key(p.x, p.y)):
				pe.hp = 1
				pe.pc = link_pc[key(p.x, p.y)]
			ens.append(pe)
		if boss != null:
			ens.append({x = boss.x, y = boss.y, type = "?", hits = [], boss = true})
		var built := build_doms(sol)
		var m := {W = W, H = H, cells = cells, enemies = ens, doms = built[0], balls = balls.duplicate(true)}
		Rules.simulate(m, built[1], true, relics)
		for d in m.doms:
			if not d.get("fell", false):
				return null
		# 적 종류 정하기: 정답 연쇄로 쓰러지는 적만 고름
		var pool := []
		for k in FOES:
			if k != "boss" and FOES[k].lv <= cfg.get("lv", st + 1):
				pool.append(k)
		if cfg.has("foes"):
			pool = cfg.foes.duplicate()
		var real := []
		for e in ens:
			var els := []
			for h in e.hits:
				els.append(h.el)
			if els.is_empty():
				return null
			if e.get("boss", false) and cfg.th == "normal":
				# 노말 테마 보스: 속성 없이 맞은 횟수만큼 체력
				if els.size() < cfg.get("bhp_min", 3):
					return null
				real.append({x = e.x, y = e.y, type = "boss", imm = "", weak = "", hp = els.size(), max = els.size(), kind = cfg.get("kind", "boss")})
				continue
			if e.get("boss", false):
				var cyc := ["fire", "water", "elec"]
				cyc.shuffle()
				var bhp := 0
				for n in els.size():
					bhp += Rules.dmg_of({type = "boss", imm = "", weak = cyc[n % 3]}, els[n], relics)
				if bhp < cfg.get("bhp_min", 3):
					return null
				real.append({x = e.x, y = e.y, type = "boss", imm = "", weak = cyc[0], cyc = cyc, hn = 0, hp = bhp, max = bhp})
				continue
			var ok := []
			for k in pool:
				if e.has("pc") and FOES[k].pc != e.pc:
					continue
				var sum := 0
				for el in els:
					sum += Rules.dmg_of({type = k}, el, relics)
				if sum >= FOES[k].hp:
					ok.append(k)
			if ok.is_empty():
				return null
			ok.sort_custom(func(a, b): return FOES[a].lv > FOES[b].lv)
			var tfoe: String = TFOE.get(cfg.th, "")
			var k: String
			if tfoe in ok and randf() < 0.5:
				k = tfoe
			elif randf() < 0.35:
				k = ok[0]
			else:
				k = Rules.pick(ok)
			var o0 = e.path[0] if e.has("path") else e
			real.append({x = o0.x, y = o0.y, type = k, hp = FOES[k].hp, max = FOES[k].hp})
		# 진짜 적으로 한 번 더 확인 (물에 밀리는 적은 체력에 따라 움직임이 달라질 수 있음)
		var built2 := build_doms(sol)
		var chk := {W = W, H = H, cells = cells, enemies = real.duplicate(true), doms = built2[0], balls = balls.duplicate(true)}
		Rules.simulate(chk, built2[1], true, relics)
		for e in chk.enemies:
			if not e.get("dead", false):
				return null
		for d in chk.doms:
			if not d.get("fell", false):
				return null
		var fixed := []
		var sol_out := []
		for ti in sol.size():
			var tl := []
			for s in sol[ti]:
				if s.fixed:
					fixed.append({x = s.x, y = s.y, dir = s.dir, p = s.fp.duplicate(), fixed = true})
				else:
					var vp: bool = hand[s.pi].get("virtual", false)   # 가방에 없는 도미노 (캡슐로 구해야 함)
					tl.append({x = s.x, y = s.y, dir = s.dir, pi = -1 if vp else s.pi, turn = ti, p = hand[s.pi]})
			sol_out.append(tl)
		return {W = W, H = H, cells = cells, enemies = real, balls = balls, theme = cfg.th, doms = fixed, sol = sol_out}

	# 이 종류 도미노가 c에서 a 방향으로 넘어질 때 닿는 칸이 비어 있는지
	func fits(k: String, c: Vector2i, a: int) -> bool:
		var f: Vector2i = D8[a]
		if k == "big":
			return is_free(c + f) and is_free(c + f * 2)
		if k == "split":
			return is_free(c + D8[(a + 1) % 8]) and is_free(c + D8[(a + 7) % 8])
		return is_free(c + f)

	# 정답 배치를 도미노 목록으로. [도미노들, 각 줄 첫 도미노 번호들]
	func build_doms(sol: Array) -> Array:
		var all := []
		var starts := []
		for t in sol:
			starts.append(all.size())
			for s in t:
				all.append({x = s.x, y = s.y, dir = s.dir, fixed = s.fixed, p = s.fp if s.fixed else hand[s.pi]})
		return [all, starts]


static func try_gen(st: int, cfg: Dictionary, hand: Array, strict: bool, relics: Dictionary):
	var g := Gen.new()
	g.st = st
	g.cfg = cfg
	g.hand = hand
	g.relics = relics
	return g.try_gen(strict)


# 판이 속한 묶음 (테마 고르기 칸): tm이 있으면 그것(예: 튜토리얼), 없으면 테마
static func group_of(i: int) -> String:
	return LEVELS[i].get("tm", LEVELS[i].th)

# 테마 하나에 속한 판 번호들 (LEVELS 안의 순서)
static func theme_levels(th: String) -> Array:
	var r := []
	for i in LEVELS.size():
		if group_of(i) == th:
			r.append(i)
	return r

# 저장용 판 이름표: 테마_몇째판 (예: normal_3)
static func level_id(i: int) -> String:
	var th: String = group_of(i)
	return "%s_%d" % [th, theme_levels(th).find(i) + 1]

# 스테이지 모드 맵: 같은 번호면 항상 같은 맵 (씨앗 번호를 정해 두고 만듦)
static func level_hand(i: int) -> Array:
	var h := []
	var n := 0
	for s in LEVELS[i].hand:
		var a: PackedStringArray = s.split(":")
		h.append({k = a[0], el = a[1] if a.size() > 1 else "", id = n})
		n += 1
	# 여유 블럭 2개 (사용자 결정 12-13): 가방에 가장 많은 종류부터 하나씩 더 줌 → 깨기는 조금 편하고,
	# 별 "목표 개수 이하"는 최소 풀이를 찾아야 얻음. 정답(sol)은 앞쪽 번호를 쓰므로 뒤에 붙여도 안전
	var cnt := {}
	for x in h:
		var key: String = x.k + ":" + x.el
		cnt[key] = cnt.get(key, 0) + 1
	var keys := cnt.keys()
	keys.sort_custom(func(p, q): return cnt[p] > cnt[q])
	for j in SPARE:
		var a2: PackedStringArray = keys[j % keys.size()].split(":")
		h.append({k = a2[0], el = a2[1], id = n})
		n += 1
	return h
const SPARE := 2

# 정답 글자의 넷째 칸: b=2칸, w/f/e=물/불/전기 도미노 (예: "3,4,0,bw" = 물 2칸)
const EL_TAG := {water = "w", fire = "f", elec = "e"}
static func sol_tag(k: String, el: String) -> String:
	var t: String = ("b" if k == "big" else "") + EL_TAG.get(el, "")
	return "," + t if t != "" else ""

# 손으로 그린 맵 읽기. 글자 하나가 한 칸:
#  ~ 물  = 전선  , 물웅덩이  % 나무더미  ^ 용암  (속성 말: f k i d z)
#  . 바닥  # 바위  o 구멍  P 밀기 칸  p(E) 폰  b 비숍  n 나이트  r 룩  B 보스  O 구슬  s 스위치  D 문  0~7 회색 도미노(보는 방향)
#  정답(sol)은 "x,y,방향 x,y,방향 ..." (방향 0=→ 1=↘ 2=↓ 3=↙ 4=← 5=↖ 6=↑ 7=↗), 2칸 도미노는 "x,y,방향,b"
static func parse_level(L: Dictionary, hand: Array) -> Dictionary:
	var rows: Array = L.map
	var W: int = rows[0].length()
	var H: int = rows.size()
	var cells := []
	var ens := []
	var balls := []
	var doms := []
	for y in H:
		for x in W:
			var ch: String = rows[y][x]
			var c := {t = "f", push = false}
			match ch:
				"#": c.t = "rock"
				"~": c.t = "water"
				"=": c.t = "wire"
				",": c.t = "puddle"
				"%": c.t = "wood"
				"^": c.t = "lava"
				"f", "k", "i", "d", "z":
					# 속성 말: f 불 폰 k 물 나이트(체력2) i 전기 룩(체력2) d 물 비숍 z 전기 폰
					var ty2: String = {f = "flame", k = "iron", i = "ice", d = "drop", z = "spark"}[ch]
					var fo: Dictionary = FOES[ty2]
					ens.append({x = x, y = y, type = ty2, pc = fo.pc, hp = fo.hp, max = fo.hp, imm = fo.imm, weak = fo.weak})
				"o": c.t = "hole"
				"s": c.t = "sw"
				"D": c.t = "door"
				"P": c.push = true
				"E", "p", "b", "n", "r":
					# 말: p(E) 폰, b 비숍, n 나이트, r 룩. 노말 테마라 모두 체력 1, 속성 없음
					var pc: String = {E = "pawn", p = "pawn", b = "bishop", n = "knight", r = "rook"}[ch]
					var ty: String = {pawn = "slime", bishop = "drop", knight = "iron", rook = "ice"}[pc]
					ens.append({x = x, y = y, type = ty, pc = pc, hp = 1, max = 1, imm = "", weak = ""})
				"B":
					var bh: int = L.get("bhp", 3)
					ens.append({x = x, y = y, type = "boss", imm = "", weak = L.get("bweak", ""), hp = bh, max = bh, kind = L.get("kind", "boss")})
				"O": balls.append({x = x, y = y})
				_:
					if ch >= "0" and ch <= "7":
						doms.append({x = x, y = y, dir = int(ch), p = FIXP.duplicate(), fixed = true})
			cells.append(c)
	# 선택 사항. 기존 맵 기호의 체력과 이동은 유지하고 지정한 칸의 속성만 바꾼다.
	# elements = {"2,1":"fire", "3,1":"water", "4,1":"elec", "5,1":""}
	var elements: Dictionary = L.get("elements", {})
	for enemy in ens:
		var cell_key := "%d,%d" % [enemy.x, enemy.y]
		if elements.has(cell_key) and EL.has(elements[cell_key]):
			enemy.imm = elements[cell_key]
			enemy.weak = {"":"", "fire":"water", "water":"elec", "elec":"fire"}[enemy.imm]
	# 말 밑의 지형 (예: 전선 위에 선 말) "x,y,wire x,y,wire"
	for part in String(L.get("under", "")).split(" ", false):
		var u: PackedStringArray = part.split(",")
		cells[int(u[1]) * W + int(u[0])].t = u[2]
	var tl := []
	var used := {}
	for part in String(L.get("sol", "")).split(" ", false):
		var a: PackedStringArray = part.split(",")
		var tag: String = a[3] if a.size() > 3 else ""
		var want := "big" if tag.contains("b") else "n"   # 넷째 칸 b = 2칸 도미노
		var wel := ""
		for e2 in EL_TAG:
			if tag.contains(EL_TAG[e2]):
				wel = e2
		var pi := -1
		for j in hand.size():
			if not used.has(j) and hand[j].k == want and hand[j].el == wel:
				pi = j
				break
		used[pi] = true
		tl.append({x = int(a[0]), y = int(a[1]), dir = int(a[2]), pi = pi, turn = 0, p = hand[pi]})
	return {W = W, H = H, cells = cells, enemies = ens, balls = balls, theme = L.th, doms = doms, sol = [tl]}

static func gen_level(i: int) -> Dictionary:
	if LEVELS[i].has("map"):
		return parse_level(LEVELS[i], level_hand(i))
	var cfg: Dictionary = LEVELS[i].duplicate(true)
	var hand := level_hand(i)
	seed(7919 * (i + 1) + 13)
	var r = {}
	# 잘 안 만들어지면 조건을 조금씩 풀어 줌 (가방 거의 다 쓰기 → 반사벽 필수)
	for stage_try in 3:
		if stage_try == 1:
			cfg.loose = true
		if stage_try == 2:
			cfg.erase("need_mir")
			cfg.erase("need_door")
		for a in 8000:
			var g = try_gen(i + 1, cfg, hand, true, {})
			if g != null:
				r = g
				break
		if not r.is_empty():
			break
	randomize()
	return r

# 여러 장 만들어 보고 가장 어려운 맵 (못 만들면 null)
static func gen_best(st: int, cfg: Dictionary, hand: Array, relics: Dictionary, lap: int):
	var want := mini(4 + lap * 4, 24)
	var best = null
	var best_sc := -1
	var got := 0
	for a in 6000:
		var r = try_gen(st, cfg, hand, false, relics)
		if r == null:
			continue
		var sc := hard_score(r)
		if sc > best_sc:
			best = r
			best_sc = sc
		got += 1
		if got >= want:
			break
	return best

# ===== 도전 모드 필요 도미노 수 (사용자 결정 12-19) =====
#  가방이 크든 작든 판마다 "정답에 쓰는 내 도미노 수"는 스테이지 번호로 정해져요.
#  가방에 남는 도미노는 여유분(실수해도 되는 몫), 모자라면 코인으로 캡슐을 사서 채워야 해요.
#  NEED_TABLE[i] = (i+1)번째 판. 표가 끝나면 2판마다 +1, NEED_MAX에서 멈춤
const NEED_TABLE := [3, 3, 4, 4, 5, 5, 6, 6, 7]   # 1바퀴 (9번째 = 보스)
const NEED_STEP := 2     # 2바퀴부터는 2판마다 +1 (12-19 사용자: 더 가파르게)
const NEED_MAX := 16     # 이보다 많으면 판이 너무 빽빽해서 맵이 잘 안 만들어져요
const NEED_MAX_BOSS := 14   # 보스판은 보스 체력 조건까지 맞춰야 해서 조금 낮게
const SHOP_PIECES := 3   # 상점 캡슐 하나로 "확실히" 얻는 도미노 수 (꾸러미는 3~5개, 적게 잡음)

static func need_curve(stage: int) -> int:
	if stage <= NEED_TABLE.size():
		return NEED_TABLE[stage - 1]
	@warning_ignore("integer_division")
	var up := (stage - NEED_TABLE.size() - 1) / NEED_STEP + 1
	var cap := NEED_MAX_BOSS if stage % 9 == 0 else NEED_MAX
	return mini(NEED_TABLE[-1] + up, cap)

# 이 판에 쓸 수 있는 도미노 수 = 가방(노말 테마는 기본 블럭만) + 가진 코인으로 살 수 있는 만큼
static func usable_pieces(th: String, hand: Array) -> Array:
	if th == "normal":
		return hand.filter(func(p): return p.k == "n" and p.el == "")
	return hand.duplicate()

static func buyable(coins: int, cost: int) -> int:
	@warning_ignore("integer_division")
	return coins / cost * SHOP_PIECES

# 실제로 이 판에 필요한 개수: 곡선 값, 단 가방 + 살 수 있는 수를 넘지 않게
static func need_for(stage: int, th: String, hand: Array, coins: int, cost: int) -> int:
	var have := usable_pieces(th, hand).size() + buyable(coins, cost)
	return clampi(need_curve(stage), 1, maxi(1, have))

# 필요 개수(need)만큼 도미노를 골라 맵 만들기. 가방이 모자라면 모자란 수만큼 "가방에 없는 기본 도미노"를 넣어 만들어요
#  (그 몫은 판 중에 캡슐을 사서 채워야 깰 수 있음). 잘 안 만들어지면 1개씩 줄여 봄
static func gen_need(st: int, cfg0: Dictionary, hand: Array, relics: Dictionary, lap: int, need: int):
	var te: String = THE.get(cfg0.th, "")
	var pool := usable_pieces(cfg0.th, hand)
	for n in range(need, maxi(0, need - 3), -1):
		var sub := []
		var rest := pool.duplicate()
		rest.shuffle()
		# 테마 속성 도미노는 하나 꼭 넣음 (속성 지형을 쓰는 판이 되게)
		if te != "":
			for j in rest.size():
				if rest[j].el == te:
					sub.append(rest.pop_at(j))
					break
		while sub.size() < n and not rest.is_empty():
			sub.append(rest.pop_back())
		var j2 := 0
		while sub.size() < n:   # 모자란 몫: 캡슐에 가장 흔한 기본 1칸
			sub.append({k = "n", el = "", id = -100 - j2, virtual = true})
			j2 += 1
		var c := need_cfg(cfg0, n)
		var r = gen_best(st, c, sub, relics, lap) if lap > 0 else _gen_first(st, c, sub, relics)
		if r != null:
			# 정답의 도미노 번호를 골라 둔 목록 번호 → 실제 가방 번호로 바꿈
			for t in r.sol:
				for x in t:
					if x.pi >= 0:
						var id = sub[x.pi].id
						x.pi = -1
						for h in hand.size():
							if hand[h].id == id:
								x.pi = h
								break
			r.need = n
			r.extra = j2
			return r
	return null

# 필요 개수 n에 맞게 맵 설정을 고침: 줄 하나가 너무 길면 맵이 잘 안 만들어져서
#  내 도미노가 한 줄에 NEED_PER_LINE개쯤 되게 밀기 칸(줄)을 늘리고, 많으면 판도 조금 넓힘
const NEED_PER_LINE := 4
static func need_cfg(cfg0: Dictionary, n: int) -> Dictionary:
	var c := cfg0.duplicate(true)
	c.exact = true
	var lines := ceili(n / float(NEED_PER_LINE))
	c.ch = clampi(maxi(c.ch, lines), 1, mini(n, 4))
	# 보스판: 마지막 줄은 보스 대신 졸개를 치며 남은 도미노를 다 씀 (보스에 닿으면 줄이 끝나서 개수를 못 맞추니까)
	if c.get("boss", false):
		c.ch = clampi(maxi(c.ch, 4), 1, n)   # 보스 체력을 채우려면 보스로 가는 줄이 3개는 있어야 함
	if c.get("boss", false) and c.ch >= 2:
		c.boss_lines = mini(c.get("boss_lines", c.ch), c.ch - 1)
		# 보스 최소 체력은 보스로 가는 줄 수 + 1까지만 (기본 도미노는 한 번에 1씩 깎으니, 바퀴가 돌수록 체력만 높으면 맵이 안 만들어짐)
		c.bhp_min = mini(c.get("bhp_min", 3), c.boss_lines + 1)
	@warning_ignore("integer_division")
	var grow := maxi(0, n - 6) / 2
	c.W = mini(13, c.W + grow)
	c.H = mini(9, c.H + grow)
	# 줄 하나에 들어갈 길이 (회색 도미노 몫까지): 마지막 줄은 남은 걸 다 씀
	var per: float = float(n) / c.ch / (1.0 - float(c.get("pre", 0.0)))
	c.len = [maxi(1, int(per) - 1), maxi(2, int(ceil(per)) + 1)]
	if c.get("boss", false):
		c.len = cfg0.len.duplicate()   # 보스로 가는 줄은 보스에 닿을 때까지 가야 하니 원래 길이
	return c

static func _gen_first(st: int, cfg: Dictionary, hand: Array, relics: Dictionary):
	for a in 30000:
		var r = try_gen(st, cfg, hand, false, relics)
		if r != null:
			return r
	return null

# 맵이 얼마나 어려운지 대충 매긴 점수: 적 수(체력 2 이상은 더 쳐줌) + 정답에 놓아야 하는 도미노 수
static func hard_score(m: Dictionary) -> int:
	var sc := 0
	for e in m.enemies:
		sc += 2 + (1 if e.hp >= 2 else 0)
	for t in m.sol:
		sc += t.size()
	return sc

# lap = 도전 모드 몇째 바퀴인지 (0부터).
#  2바퀴째부터는 1판으로 쉬워지지 않게, 판 크기·줄 수 같은 숫자는 8판(보스 바로 앞) 값에서 시작하고
#  테마(물·전기·용암 지형)만 바퀴를 따라 돌아요.
#  그리고 맵을 여러 장 만들어 본 뒤 가장 어려운 맵을 골라요. 바퀴가 돌수록 더 많이 만들어 보고 고름
#  (맵 만들기는 긴 줄일수록 실패가 많아서, 숫자만 키우면 오히려 짧고 쉬운 맵만 살아남기 때문)
static func gen(st: int, hand: Array, relics: Dictionary, lap: int = 0, need: int = 0) -> Dictionary:
	var cfg: Dictionary = STAGES[st - 1].duplicate(true)
	if lap > 0:
		if not cfg.get("boss", false):
			var top: Dictionary = STAGES[7]
			for k in ["W", "H", "ch", "rocks", "holes", "pre"]:
				cfg[k] = top[k]
			cfg.len = [5, 9]
		cfg.W = mini(13, cfg.W + lap)
		cfg.H = mini(9, cfg.H + lap)
		cfg.rocks += lap
		cfg.holes += mini(lap, 2)
		cfg.lv = 9 + lap * 4
		if cfg.get("boss", false):
			cfg.bhp_min = 3 + lap
	cfg.ch = maxi(1, mini(cfg.ch, hand.size()))
	# 필요 개수가 정해져 있으면 (도전 모드, 사용자 결정 12-19): 정답이 딱 그 개수만큼 내 도미노를 씀
	if need > 0:
		var r_need = gen_need(st, cfg, hand, relics, lap, need)
		if r_need != null:
			return r_need
	if lap > 0:
		var want := mini(4 + lap * 4, 24)   # 몇 장 만들어 보고 고를지
		var best = null
		var best_sc := -1
		var got := 0
		for a in 9000:
			var r = try_gen(st, cfg, hand, false, relics)
			if r == null:
				continue
			var sc := hard_score(r)
			if sc > best_sc:
				best = r
				best_sc = sc
			got += 1
			if got >= want:
				break
		if best != null:
			return best
	for a in 8000:
		var r = try_gen(st, cfg, hand, a < 6000, relics)
		if r != null:
			return r
	# 잘 안 만들어지면 정답 길이만 조금 줄여서 다시 (곧바로 아주 쉬운 판으로 떨어지지 않게)
	var c1 := cfg.duplicate(true)
	c1.len = [maxi(2, cfg.len[0] - 3), cfg.len[1]]
	for a in 4000:
		var r = try_gen(st, c1, hand, false, relics)
		if r != null:
			return r
	var c2 := cfg.duplicate(true)
	c2.ch = 1
	c2.len = [1, 2]
	c2.boss = false
	for a in 6000:
		var r = try_gen(st, c2, hand, false, relics)
		if r != null:
			return r
	return {}
