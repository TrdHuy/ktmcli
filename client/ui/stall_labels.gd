extends Control

const REFERENCE := Vector2(2230,1080)
const SIGN := Vector2(301.6803,42.82528)
var plate := StyleBoxTexture.new()
var active := {}
var free_signs := []
var selected := 0
var generation := -1
var tick := 0

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE

func allocate() -> Button:
	if free_signs:
		return free_signs.pop_back()
	var sign := Button.new()
	sign.focus_mode = FOCUS_NONE
	sign.clip_text = true
	sign.size = SIGN
	sign.add_theme_font_size_override("font_size",26)
	sign.add_theme_constant_override("outline_size",3)
	sign.add_theme_color_override("font_outline_color",Color.BLACK)
	for state in ["normal","pressed","hover","hover_pressed"]:
		sign.add_theme_stylebox_override(state,plate)
		sign.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",Color("f8ff00"))
	add_child(sign)
	return sign

func release(id:int):
	var sign:Button = active[id].sign
	sign.hide()
	sign.pressed.disconnect(active[id].callback)
	sign.text = ""
	active.erase(id)
	free_signs.append(sign)
	if selected==id:
		selected = 0

func pick(id:int):
	var row:Dictionary = active.get(id,{})
	if row and not row.leader and row.sign.is_visible_in_tree():
		selected = id

func take() -> int:
	var id := selected
	selected = 0
	return id

func update_rows(rows:Array,vendors:Dictionary,own:String,zoom:float,scene:int,now:int,sheet:Texture2D=null):
	if not (active or vendors or own):
		return
	if plate.texture!=sheet:
		plate.texture = sheet
		plate.region_rect = Rect2(776,58,317,45)
	if generation!=scene:
		for id in active.keys():
			release(id)
		generation = scene
	tick += 1
	var ratio := get_viewport_rect().size/REFERENCE
	var scale_factor := minf(ratio.x,ratio.y)
	for row in rows:
		var text:String = own if row.leader else vendors.get(row.id,"")
		if not text:
			continue
		var id:int = row.id
		if active.has(id) and active[id].leader!=row.leader:
			release(id)
		if not active.has(id):
			var sign := allocate()
			sign.hide()
			var clicked := pick.bind(id)
			sign.pressed.connect(clicked)
			active[id] = {"sign":sign,"leader":row.leader,"callback":clicked,"due":now+(1000 if row.leader else 100)}
		var entry:Dictionary = active[id]
		entry.seen = tick
		var label:Button = entry.sign
		if label.text!=text:
			label.text = text
		if now<entry.due:
			continue
		var foot:Vector2 = row.point+Vector2(0,90 if row.mounted else 70)*zoom
		var pos := foot-Vector2(0,130)*zoom-Vector2(SIGN.x*0.5,SIGN.y)*scale_factor
		if label.scale.x!=scale_factor:
			label.scale = Vector2.ONE*scale_factor
		if label.position!=pos:
			label.position = pos
		if not label.visible:
			label.show()
	if active.size()>0:
		for id in active.keys():
			if active[id].seen!=tick:
				release(id)
