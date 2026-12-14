extends Node2D

const MotionPad = preload("res://gesture.gd")
const INK := Color("112f3c")
const JADE := Color("69d6bf")
const SUN := Color("f7be76")
var pad := MotionPad.new()
var catalog: Dictionary
var atlas := {}
var travel := Vector2.ZERO
var population := 1
var mode := "hover"
var clock_ms := 0.0
var timings := []
var caption := Label.new()

func _ready() -> void:
	var began := Time.get_ticks_msec()
	catalog = JSON.parse_string(FileAccess.get_file_as_string("res://generated/motion.json"))
	for motion in ["hover","stride","pulse"]:
		if not catalog.has(motion) or catalog[motion].poses.size() != 64:
			push_error("Invalid pose manifest")
			return
		atlas[motion] = {}
		for plane in catalog[motion].poses[0].stack:
			var sheet := load("res://generated/%s_%s.png" % [motion,plane])
			if sheet == null:
				push_error("Missing plane")
				return
			atlas[motion][plane] = sheet
	add_child(caption)
	caption.position = Vector2(52,34)
	caption.add_theme_font_size_override("font_size",22)
	caption.add_theme_color_override("font_color",JADE)
	print("FIELD_READY import_ms=",Time.get_ticks_msec()-began)

func _input(sample: InputEvent) -> void:
	match pad.accept(sample,get_viewport_rect().size):
		"pulse":
			mode = "pulse"
			clock_ms = 0
		"density":
			population = 50 if population == 1 else 1
			timings.clear()

func _notification(reason: int) -> void:
	if reason in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		pad.clear_motion()

func _process(seconds: float) -> void:
	travel += pad.intent*seconds*205
	clock_ms += seconds*1000
	if mode != "pulse" or clock_ms >= 8*catalog.pulse.ticks:
		var next_motion := "hover" if pad.intent.is_zero_approx() else "stride"
		if next_motion != mode:
			mode = next_motion
			clock_ms = 0
	caption.text = "WAYFARER   /   LAB\n%s    •    %d FPS" % [mode.to_upper(),Engine.get_frames_per_second()]
	timings.append(seconds*1000)
	if timings.size() == 300:
		timings.sort()
		print("FIELD_TIMING actors=",population," p50=",timings[149]," p95=",timings[284]," p99=",timings[296])
		timings.clear()
	queue_redraw()

func _draw() -> void:
	var bounds := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO,bounds),INK)
	for column in range(ceili(bounds.x/84)+2):
		for row in range(ceili(bounds.y/84)+2):
			draw_circle(Vector2(column*84,row*84)-travel.posmod(84),2,Color("26505b"))
	var focus := bounds/2 + Vector2(0,68)
	for n in population-1:
		var spacing := Vector2((n%7-3)*116,(floori(n/7.0)-3)*72-8)
		_paint(focus+spacing,n%8,0.74,n)
	_paint(focus,pad.octant,1.85,0)
	var hub := Vector2(164,bounds.y-147)
	draw_circle(hub,MotionPad.RANGE,Color("295260"))
	draw_circle(hub+pad.intent*MotionPad.RANGE,34,JADE)
	var trigger := bounds-Vector2(160,147)
	draw_circle(trigger,76,SUN)
	draw_string(ThemeDB.fallback_font,trigger+Vector2(-34,8),"PULSE",HORIZONTAL_ALIGNMENT_LEFT,-1,22,INK)
	var switch_at := Vector2(bounds.x-118,75)
	draw_circle(switch_at,44,JADE)
	draw_string(ThemeDB.fallback_font,switch_at+Vector2(-12,8),"50" if population==1 else "1",HORIZONTAL_ALIGNMENT_LEFT,-1,22,INK)

func _paint(foot: Vector2, bearing: int, scale_factor: float, phase: int) -> void:
	var sequence: Dictionary = catalog[mode]
	var beat := (floori(clock_ms/sequence.ticks)+phase)%8
	var pose: Dictionary = sequence.poses[bearing*8+beat]
	var origin := Vector2(sequence.anchor[0],sequence.anchor[1])
	var crop: Array = pose.rect
	var dimensions := Vector2(crop[2],crop[3])
	var destination := Rect2(foot-origin*scale_factor,dimensions*scale_factor)
	for plane in pose.stack:
		draw_texture_rect_region(atlas[mode][plane],destination,Rect2(Vector2(crop[0],crop[1]),dimensions))
