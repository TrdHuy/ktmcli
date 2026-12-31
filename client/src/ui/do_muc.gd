extends Node
# BẢN ĐO, KHÔNG MERGE (KiemTheMobile#442). Bật tắt từng hiệu ứng lúc đang chạy, ghi số đo mỗi 10 giây vào log với tiền tố KTM_DO.
# Đổi mức: adb shell setprop debug.ktm.do <mức>. Bỏ trống hoặc "xoay" thì tự xoay vòng, mỗi mức tắt nằm giữa hai đoạn bật đủ.
const LEVELS := ["ria","nut","mau","vien","hoi"]
const TURN := ["du","ria","du","nut","du","mau","du","vien","du","hoi","du","het"]
static var off := {}
static var casts := 0
var view
var span := 10.0
var rest := 2.0                                              # bỏ phần đầu mỗi đoạn, chờ hiệu ứng cũ tắt hẳn
var place := -1
var began := 0
var measuring := false
var first := Mark.new()
var last := Mark.new()
var previous := 0
var rows := []
var since := 0
var asked := ""

class Mark extends Node:
	var at := 0
	func _process(_dt:float):
		at = Time.get_ticks_usec()

static func tat(key:String) -> bool:
	return off.has(key)

func _ready():
	if OS.get_environment("KTM_DO_GIAY"):
		span = float(OS.get_environment("KTM_DO_GIAY"))
		rest = span*0.2
	first.process_priority = -1000000
	last.process_priority = 1000000
	add_child(first)
	add_child(last)
	RenderingServer.frame_post_draw.connect(drawn)

static func wanted() -> String:
	if OS.get_name()!="Android":
		return OS.get_environment("KTM_DO")
	var out := []
	OS.execute("/system/bin/getprop",["debug.ktm.do"],out)
	return str(out[0]).strip_edges() if out else ""

func drawn():
	var now := Time.get_ticks_usec()
	if measuring and previous:
		rows.append([(now-previous)/1000.0,(last.at-first.at)/1000.0,(now-last.at)/1000.0,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	previous = now

func _notification(what:int):
	if what==NOTIFICATION_APPLICATION_PAUSED or what==NOTIFICATION_APPLICATION_RESUMED:
		began = 0                                            # rời app thì bỏ đoạn đang đo
		measuring = false

func _process(_dt:float):
	if not view or not view.hud.is_visible_in_tree() or not view.hud.skill_bar.slots:
		began = 0
		measuring = false
		return
	var now := Time.get_ticks_usec()
	if began and now-began<span*1e6:
		if not measuring and now-began>=rest*1e6:
			measuring = true
			rows.clear()
			casts = 0
			previous = 0
			since = now
		return
	if began:
		report(now)
	begin(now)

func begin(now:int):
	asked = wanted()
	place += 1
	var level:String = asked
	if asked in ["","xoay"]:
		var turn := place/TURN.size()
		var i := place%TURN.size()
		level = TURN[i] if turn%2==0 else TURN[TURN.size()-1-i]
	apply(level)
	began = now
	measuring = false

func apply(level:String):
	var next := {}
	for key in LEVELS if level=="het" else level.split("+"):
		if key in LEVELS:
			next[key] = true
	if next.is_empty():
		level = "du"
	off = next
	set_meta("level",level)
	for slot in view.hud.skill_bar.slots:
		if tat("nut"):
			slot.light.nghi()
			slot.light.hide()
		if slot.plate:
			slot.breathe(slot.look.get("chosen",false))

func report(now:int):
	if rows.size()<10:
		return
	var middle := func(column:int) -> float: return rows.reduce(func(sum,row): return sum+row[column],0.0)/rows.size()
	var frames := rows.map(func(row): return row[0])
	frames.sort()
	print("KTM_DO doan=%d muc=%s fps=%.2f khung_ms=%.3f khung95_ms=%.3f xu_ly_ms=%.3f dung_hinh_ms=%.3f goi_ve=%.1f chieu=%d khung=%d che_do=%s"%[
		place,"du" if get_meta("level")=="du" else "tat_"+get_meta("level"),1000.0/middle.call(0),middle.call(0),frames[frames.size()*95/100],
		middle.call(1),middle.call(2),middle.call(3),casts,rows.size(),asked if asked else "xoay"])
