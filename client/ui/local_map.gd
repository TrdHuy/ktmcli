extends Control

var quick = preload("res://ui/locations.gd").new()
var world_map = preload("res://ui/world_map.gd").new()
var toggle := Button.new()
const COLORS := {"SpecialMonster":Color("c7ff55"),"SpecialBoss":Color("ff5581"),"DragonPillard":Color("fbff00"),
	"TrainArea":Color("00fff4"),"Zone":Color("ffc200"),"Teleport":Color("fffd00"),"TeamMember":Color("88ff00"),"NPC":Color("fbff00")}
const GROUPS := {"monster":"TrainArea","zone":"Zone","portal":"Teleport","npc":"NPC"}
var labels := []
var teammates := {}
var map_name := ""
const Marker = preload("res://ui/quest_marker.gd")
var states := {}
var quest_icons := {}
var animation := Marker.new()
var special := []
var poll := 0.0
var title := Label.new()
var info := Label.new()
var close := Button.new()
var go := Button.new()
var x_input := LineEdit.new()
var y_input := LineEdit.new()
var art:Texture2D
var scroll := preload("res://ui/local_scroll.gd").new()
var clipper := Control.new()
var surface := Control.new()
var bounds:Rect2:
	get: return scroll.content
	set(value): scroll.content = value
var world := Vector2.ONE
var hero := Vector2.ZERO
var goal := Vector2(-1,-1)
var npc_positions := {}
var events := []
var map_id := -1
var revision := 0

func _ready():
	hide()
	clipper.mouse_filter = MOUSE_FILTER_IGNORE
	clipper.clip_contents = true
	add_child(clipper)
	surface.mouse_filter = MOUSE_FILTER_IGNORE
	surface.draw.connect(draw_map)
	clipper.add_child(surface)
	for child in [title,info,x_input,y_input,go,close]:
		add_child(child)
		child.add_theme_font_size_override("font_size",22)
	for label in [title,info]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color",Color("ffe2a2"))
	info.add_theme_color_override("font_color",Color("ffda87"))
	x_input.placeholder_text = "X"
	y_input.placeholder_text = "Y"
	go.text = "Đến"
	close.text = "Đóng"
	go.pressed.connect(submit)
	add_child(quick)
	add_child(world_map)
	close.move_to_front()
	add_child(toggle)
	toggle.text = "Thế giới"
	toggle.size = Vector2(160,54)
	toggle.add_theme_font_size_override("font_size",20)
	toggle.pressed.connect(change_tab)
	close.pressed.connect(dismiss)

func layout(view:Vector2):
	if size==view:
		return
	size = view
	scroll.layout(view)
	clipper.position = scroll.frame.position
	clipper.size = scroll.frame.size
	quick.position = view/2+Vector2(251.15,-425.57555)*scroll.factor
	quick.size = Vector2(487.7,779.4043)*scroll.factor
	world_map.layout(view)
	toggle.position = Vector2(view.x-332,15)
	title.position = Vector2(0,25)
	title.size = Vector2(size.x,44)
	close.position = Vector2(size.x-154,15)
	close.size = Vector2(125,54)
	info.position = Vector2(0,size.y-123)
	info.size = Vector2(size.x,40)
	for i in range(3):
		var item:Control = [x_input,y_input,go][i]
		item.position = Vector2(size.x/2-228+158*i,size.y-76)
		item.size = Vector2(140,54)
	fit()

func fit():
	if art:
		scroll.center_on(art.get_size(),hero,world)
		surface.size = bounds.size
		surface.position = bounds.position-clipper.position
	surface.queue_redraw()

func present(data:Dictionary) -> int:
	revision += 1
	scroll.cancel()
	art = null
	map_id = data.id
	var locations:Dictionary = data.points
	npc_positions = locations.get("positions_by_id",{}).get("npc",{})
	quick.display(locations)
	map_name = data.name
	labels = []
	for category in GROUPS:
		for entry in locations.get(category,[]):
			if category=="npc" and not locations.has("positions_by_id"):
				npc_positions[int(entry[0])] = Vector2(entry[2],entry[3])
			labels.append({"tag":GROUPS[category],"name":entry[1],"point":Vector2(entry[2],entry[3]),"id":entry[0]})
	teammates.clear()
	special = []
	poll = 0
	world = data.world
	hero = data.hero
	update_title()
	goal = Vector2(-1,-1)
	x_input.clear()
	y_input.clear()
	info.text = "Đang tải bản đồ…"
	show()
	surface.queue_redraw()
	return revision

func receive(token:int,texture:Texture2D):
	if token!=revision or not visible:
		return
	art = texture
	info.text = "" if art else "Không thể tải bản đồ."
	fit()
	if art:
		print("PREVIEW_READY ",map_id)

func change_tab():
	if world_map.visible:
		animation.restart()
		world_map.dismiss()
		fit()
		poll = 0
		toggle.text = "Thế giới"
	elif not toggle.disabled:
		toggle.disabled = true
		events.append({"op":"open_world","token":revision})

func show_world(token:int,data:Dictionary,images:Dictionary):
	if token!=revision or not visible:
		return
	toggle.disabled = false
	if images.is_empty():
		info.text = "Không thể tải bản đồ."
		return
	toggle.text = "Khu vực"
	scroll.cancel()
	world_map.display(data,images)

func sync_quests(records,images:Dictionary):
	if not visible or world_map.visible:
		return
	var fresh := {}
	if records is Array:
		for record in records:
			if record[2]>=1 and record[2]<=6:
				fresh[record[1]] = record[2]
	quest_icons = images
	if states!=fresh:
		states = fresh
		animation.restart()
		surface.queue_redraw()

func replace_specials(items:Array):
	if visible:
		special = items
		surface.queue_redraw()

func _process(dt:float):
	if not visible or world_map.visible:
		return
	if states and animation.advance(dt):
		surface.queue_redraw()
	if scroll.advance(dt):
		surface.position = bounds.position-clipper.position
	poll -= dt
	if poll<=0:
		poll = 2
		events.append({"op":"specials"})

func dismiss():
	scroll.cancel()
	states.clear()
	npc_positions = {}
	labels.clear()
	teammates.clear()
	quest_icons = {}
	poll = 0
	special = []
	world_map.dismiss()
	quick.reset()
	toggle.disabled = false
	toggle.text = "Thế giới"
	revision += 1
	art = null
	events.clear()
	hide()

func follow(id:int,point:Vector2,allowed:bool):
	if visible and allowed and map_id==id and point!=hero:
		hero = point
		update_title()
		surface.queue_redraw()

func update_title():
	title.text = "%s (%d,%d)"%[map_name,int(hero.x/20),int(hero.y/20)]

func sync_motion(path:Array,members:Dictionary,me:int):
	if not visible or world_map.visible:
		return
	var destination := Vector2(-1,-1)
	if path and not Vector2(path.back()).is_zero_approx():
		destination = Vector2(path.back())
	if destination!=goal:
		goal = destination
		surface.queue_redraw()
	var fresh := {}
	for id in members:
		var member:Dictionary = members[id]
		if id!=me and member.map==map_id:
			fresh[id] = {"tag":"TeamMember","name":member.name,"point":Vector2(member.x,member.y)}
	if teammates!=fresh:
		teammates = fresh
		surface.queue_redraw()

func project(point:Vector2) -> Vector2:
	var ratio := point/world
	return bounds.position+Vector2(ratio.x,1-ratio.y)*bounds.size

func unproject(point:Vector2) -> Vector2:
	var ratio := (point-bounds.position)/bounds.size
	return world*Vector2(ratio.x,1-ratio.y)

func handle_places():
	for point in quick.destinations:
		request(point)
	quick.destinations.clear()

func request(point:Vector2):
	goal = point
	events.append({"op":"navigate_here","map":map_id,"position":point})
	x_input.text = str(int(point.x/20))
	y_input.text = str(int(point.y/20))
	surface.queue_redraw()

func submit():
	var x := x_input.text.strip_edges()
	var y := y_input.text.strip_edges()
	if not x.is_valid_int() or not y.is_valid_int() or x.to_int()< -2147483648 or x.to_int()>2147483647 or y.to_int()< -2147483648 or y.to_int()>2147483647:
		info.text = "Hãy nhập vào đúng định dạng tọa độ X và Y nơi cần đến."
		return
	request(Vector2(x.to_int(),y.to_int())*20)

func _gui_input(event):
	if not art or world_map.visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if scroll.begin(event.index,event.position):
				accept_event()
		elif event.index==scroll.pointer:
			if scroll.release(event.index,event.position,event.canceled):
				request(unproject(event.position))
			accept_event()
	elif event is InputEventScreenDrag and event.index==scroll.pointer:
		scroll.drag(event.index,event.position,get_viewport().get_screen_transform().get_scale())
		surface.position = bounds.position-clipper.position
		accept_event()
	elif event is InputEventMouseButton and event.pressed and scroll.frame.has_point(event.position):
		var direction:Vector2 = {MOUSE_BUTTON_WHEEL_UP:Vector2.DOWN,MOUSE_BUTTON_WHEEL_DOWN:Vector2.UP,
			MOUSE_BUTTON_WHEEL_LEFT:Vector2.LEFT,MOUSE_BUTTON_WHEEL_RIGHT:Vector2.RIGHT}.get(event.button_index,Vector2.ZERO)
		if direction!=Vector2.ZERO:
			scroll.move_to(bounds.position+direction*scroll.factor*event.factor)
			surface.position = bounds.position-clipper.position
			accept_event()

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("0c141cf5"))

# The local map uses the full segment length, but measures the angle
# from (1,0) to the segment vector in unscaled, Y-up texture coordinates.
func guide_offset() -> Vector2:
	var pixels := art.get_size()
	var segment := goal/world*pixels-hero/world*pixels
	var axis := segment-Vector2.RIGHT
	var direction := Vector2.RIGHT if axis==Vector2.ZERO else axis.normalized()
	return direction*Vector2(1,-1)*segment.length()*scroll.factor

func draw_map():
	surface.draw_set_transform(-bounds.position)
	if not art:
		return
	surface.draw_texture_rect(art,bounds,false)
	for marker in labels:
		draw_marker(marker)
	for marker in teammates.values():
		draw_marker(marker)
	for marker in special:
		draw_marker(marker)
	for id in states:
		if not npc_positions.has(id):
			continue
		var where := project(npc_positions[id])
		if not bounds.has_point(where):
			continue
		var image = quest_icons.get(animation.sprite(states[id]))
		if image:
			var span:Vector2 = image.get_size()*2*scroll.factor
			surface.draw_texture_rect(image,Rect2(where-span/2,span),false)
	var center := project(hero)
	if goal.x>=0 and bounds.has_point(project(goal)):
		surface.draw_line(center,center+guide_offset(),Color("f2c357"),2*scroll.factor)
		surface.draw_circle(project(goal),9,Color("f35454"))
	surface.draw_circle(center,10,Color("122334"))
	surface.draw_circle(center,7,Color("67edff"))

func draw_marker(marker:Dictionary):
	var where := project(marker.point)
	if not bounds.has_point(where):
		return
	var tint:Color = COLORS[marker.tag]
	var text_size := 36 if marker.tag=="Zone" else (30 if marker.tag=="TrainArea" else 20)
	var scale_factor := scroll.factor
	var pixels := maxi(12,roundi(text_size*scale_factor))
	surface.draw_circle(where,4,tint)
	var font := ThemeDB.fallback_font
	var origin := where+Vector2(6,0)
	surface.draw_string_outline(font,origin,marker.name,HORIZONTAL_ALIGNMENT_LEFT,220,pixels,3,Color.BLACK)
	surface.draw_string(font,origin,marker.name,HORIZONTAL_ALIGNMENT_LEFT,220,pixels,tint)
