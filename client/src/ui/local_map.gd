extends Control

const Spans = preload("name_spans.gd")
var quick = preload("locations.gd").new()
var world_map = preload("world_map.gd").new()
var toggle := Button.new()
const COLORS := {"SpecialMonster":Color("c7ff55"),"SpecialBoss":Color("ff5581"),"DragonPillard":Color("fbff00"),
	"TrainArea":Color("00fff4"),"Zone":Color("ffc200"),"Teleport":Color("fffd00"),"TeamMember":Color("88ff00"),"NPC":Color("fbff00")}
const GROUPS := {"monster":"TrainArea","zone":"Zone","portal":"Teleport","npc":"NPC"}
var labels := []
# Chữ của NPC và cổng đang vẽ: [vùng chữ tính từ góc hình bản đồ, chỗ đứng]. Chữ hay nằm trên mái nhà, chạm vào thì đi tới chính chỗ đó.
var written := []
const NAMED := ["NPC","Teleport"]
var teammates := {}
var map_name := ""
const Marker = preload("quest_marker.gd")
var states := {}
var quest_icons := {}
var animation := Marker.new()
const BADGE := 64.0
# Lớp huy hiệu riêng: mỗi khung chỉ vẽ lại lớp này, nền bản đồ và tên giữ nguyên. Chỉ có khi gói có huy hiệu.
var badges = null
var births := {}                                             # NPC -> lúc dấu hiện
var clock_ms := 0
var calm := false                                            # giảm chuyển động: huy hiệu đứng yên
var special := []
var poll := 0.0
var title := Label.new()
var info := Label.new()
var close := Button.new()
var go := Button.new()
var x_input := LineEdit.new()
var y_input := LineEdit.new()
var art:Texture2D
var scroll := preload("local_scroll.gd").new()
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
# Khung dựng từ prefab, null khi gói nội dung chưa có: lúc đó dùng bảng vẽ bằng code.
var window
# Tab người chơi vừa chọn, có thể còn chờ dữ liệu bản đồ thế giới.
var wanted := 0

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
	for input in [x_input,y_input]:
		input.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
		input.select_all_on_focus = true                    # gõ là thay số cũ, như ô nhập của Unity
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

# Đổi sang khung dựng từ prefab. Hình bản đồ, danh sách và các bản đồ khác vẫn do các phần cũ giữ, chỉ đổi chỗ và cách vẽ.
func dress(layout_data:Dictionary,kit=null):
	if window or layout_data.is_empty():
		return
	var next := preload("map_window.gd").new()
	next.ink(kit)
	if not next.build(layout_data):
		push_warning("Bố cục bảng Bản Đồ trong gói nội dung thiếu phần cần dùng, giữ bảng cũ")
		next.free()
		return
	window = next
	add_child(window)
	move_child(window,0)
	for node in [title,close,toggle,go]:
		node.hide()
	for i in 2:
		var input:LineEdit = [x_input,y_input][i]
		remove_child(input)
		window.seat_input(window.FIELDS[i],input)
		if window.kit:
			window.kit.write(input,window.kit.TEXT,34)
			input.add_theme_color_override("caret_color",window.kit.INK)
			input.add_theme_color_override("font_placeholder_color",Color(window.kit.INK,0.75))
	window.press(window.CLOSE).pressed.connect(dismiss)
	window.press(window.GO).pressed.connect(submit)
	for index in window.PAGES.size():
		window.tab_button(index).pressed.connect(choose_tab.bind(index))
	scroll.cover = true
	clipper.mouse_filter = MOUSE_FILTER_PASS                # khung ở dưới chặn chạm, vùng bản đồ thì chuyển cho bảng này
	quick.dress(window)
	world_map.dress(window)
	info.add_theme_constant_override("outline_size",6)
	info.add_theme_color_override("font_outline_color",Color.BLACK)
	info.move_to_front()
	if size:
		arrange(size)
	queue_redraw()

func arrange(view:Vector2):
	window.layout(view)
	quick.scale = window.scale
	quick.position = window.area(window.LIST).position+Vector2(0,window.specs[window.LIST+"/Viewport"].rect[1])*window.scale
	quick.size = Vector2(window.specs[window.LIST+"/Viewport"].rect[2],window.specs[window.LIST+"/Viewport"].rect[3])
	info.position = Vector2(scroll.frame.position.x,scroll.frame.end.y-48)
	info.size = Vector2(scroll.frame.size.x,40)
	world_map.place(window.area(window.PAGES[window.Tab.WORLD]+window.BOARD),window.area(window.GUILDS),scroll.factor)
	fit()

# Bốn tab của khung. Ba tab sau cần dữ liệu bản đồ thế giới, tải ở lần mở đầu tiên.
func choose_tab(index:int):
	wanted = index
	info.text = "" if art or index!=window.Tab.LOCAL else "Đang tải bản đồ…"
	if index==window.Tab.LOCAL:
		if world_map.visible:
			change_tab()
	elif world_map.visible:
		open_wanted()
	else:
		clipper.hide()
		quick.hide()
		if not toggle.disabled:
			toggle.disabled = true
			events.append({"op":"open_world","token":revision})
		info.text = "Đang tải bản đồ…"
		return
	show_page()

func open_wanted():
	match wanted:
		window.Tab.WORLD: world_map.open_area(-1)
		window.Tab.COLONY: world_map.query()
		window.Tab.CROSS: world_map.open_cross()

func show_page():
	clipper.visible = wanted==window.Tab.LOCAL
	quick.visible = clipper.visible
	window.open_tab(window.TABS,wanted)

func layout(view:Vector2):
	if size==view:
		return
	size = view
	scroll.layout(view)
	clipper.position = scroll.frame.position
	clipper.size = scroll.frame.size
	if window:
		arrange(view)
		return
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
	if window:
		world_map.dismiss()
		toggle.disabled = false                             # yêu cầu cũ mang token cũ, sẽ không có hồi âm
		wanted = window.Tab.LOCAL
		show_page()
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
	if window and wanted==window.Tab.LOCAL:                 # người chơi đã quay lại bản đồ khu vực
		return
	if images.is_empty():
		if window:
			wanted = window.Tab.LOCAL
			show_page()
		info.text = "Không thể tải bản đồ."
		return
	toggle.text = "Khu vực"
	scroll.cancel()
	world_map.display(data,images)
	if window:
		info.text = ""
		open_wanted()
		show_page()

func sync_quests(records,images:Dictionary):
	if not visible or world_map.visible:
		return
	var fresh := {}
	if records is Array:
		for record in records:
			if record[2]>=1 and record[2]<=6:
				fresh[record[1]] = record[2]
	quest_icons = images
	if not badges and images.has("quest_badges"):
		badges = Control.new()
		badges.mouse_filter = MOUSE_FILTER_IGNORE
		badges.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		badges.set_anchors_preset(PRESET_FULL_RECT)         # Control cỡ 0 bị bỏ qua lúc vẽ khi góc của nó nằm ngoài vùng cắt
		badges.draw.connect(draw_badges)
		surface.add_child(badges)
	if states!=fresh:
		for id in states:
			if fresh.get(id)!=states[id]:
				births.erase(id)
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
	clock_ms = Time.get_ticks_msec()
	if badges:
		badges.queue_redraw()
	elif states and animation.advance(dt):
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
	births.clear()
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
	if window:
		window.show_place(map_name,Vector2i(hero/20))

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

# Chỗ người chơi muốn tới: chạm trúng tên thì là nơi mang tên đó, hai tên đè nhau thì lấy tên gần ngón hơn.
func aimed(point:Vector2) -> Vector2:
	var place = Spans.under(written,point-bounds.position,6*scroll.factor)
	return place if place!=null else unproject(point)

# Chỗ bấm được mà lời dẫn không nên che (guide_layer.gd): tên trên bản đồ thế giới, gần nhân vật nhất đứng đầu, rồi nút đóng và các tab.
func picks() -> Array:
	var keys:Array = [window.press(window.CLOSE)]+range(window.PAGES.size()).map(window.tab_button) if window else [close,toggle]
	return (world_map.picks() if world_map.visible else [])+keys.map(func(key): return key.get_global_rect())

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
				request(aimed(event.position))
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
	if window:
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("0c141cf5"))

# The local map uses the full segment length, but measures the angle
# from (1,0) to the segment vector in unscaled, Y-up texture coordinates.
func guide_offset() -> Vector2:
	var pixels := art.get_size()
	var segment := goal/world*pixels-hero/world*pixels
	var axis := segment-Vector2.RIGHT
	var direction := Vector2.RIGHT if axis==Vector2.ZERO else axis.normalized()
	return direction*Vector2(1,-1)*segment.length()*scroll.factor*scroll.zoom

func draw_map():
	surface.draw_set_transform(-bounds.position)
	if not art:
		return
	surface.draw_texture_rect(art,bounds,false)
	written.clear()
	for marker in labels:
		draw_marker(marker)
	for marker in teammates.values():
		draw_marker(marker)
	for marker in special:
		draw_marker(marker)
	for id in states:
		if badges or not npc_positions.has(id):
			continue
		var where := project(npc_positions[id])
		if not bounds.has_point(where):
			continue
		var image = quest_icons.get(animation.sprite(states[id]))
		if image:
			var span:Vector2 = image.get_size()*2*scroll.factor
			surface.draw_texture_rect(image,Rect2(where-span/2,span),false)
	if not badges:
		draw_hero(surface)

# Dấu của mình và đường đi nằm trên huy hiệu.
func draw_badges():
	badges.draw_set_transform(-bounds.position)
	if not art:
		return
	var marks := []
	for id in states:
		if npc_positions.has(id) and bounds.has_point(project(npc_positions[id])):
			marks.append([states[id],project(npc_positions[id]),BADGE*scroll.factor,id*0.37,births.get_or_add(id,clock_ms)])
	if marks:
		Marker.paint(badges,quest_icons,marks,clock_ms,calm)
	draw_hero(badges)

func draw_hero(board:Control):
	var center := project(hero)
	if window:
		draw_route(board,center)
		return
	if goal.x>=0 and bounds.has_point(project(goal)):
		board.draw_line(center,center+guide_offset(),Color("f2c357"),2*scroll.factor)
		board.draw_circle(project(goal),9,Color("f35454"))
	board.draw_circle(center,10,Color("122334"))
	board.draw_circle(center,7,Color("67edff"))

func draw_route(board:Control,center:Vector2):
	if goal.x>=0 and bounds.has_point(project(goal)):
		board.draw_line(center,center+guide_offset(),window.shade(window.specs[window.PATH].image.color),2*scroll.factor)
		window.pin(board,window.FLAG,project(goal),scroll.factor)
	window.pin(board,window.LEADER,center,scroll.factor)

func draw_marker(marker:Dictionary):
	var where := project(marker.point)
	if not bounds.has_point(where):
		return
	if window:
		var box:Rect2 = window.mark(surface,marker.tag,where,marker.name,scroll.factor)
		if marker.tag in NAMED and box.has_area():
			written.append([Rect2(box.position-bounds.position,box.size),marker.point])
		return
	var tint:Color = COLORS[marker.tag]
	var text_size := 36 if marker.tag=="Zone" else (30 if marker.tag=="TrainArea" else 20)
	var scale_factor := scroll.factor
	var pixels := maxi(12,roundi(text_size*scale_factor))
	surface.draw_circle(where,4,tint)
	var font := ThemeDB.fallback_font
	var origin := where+Vector2(6,0)
	for part in Spans.read(marker.name,tint):
		var room := where.x+226-origin.x
		if room<=0:
			break
		surface.draw_string_outline(font,origin,part[0],HORIZONTAL_ALIGNMENT_LEFT,room,pixels,3,Color.BLACK)
		surface.draw_string(font,origin,part[0],HORIZONTAL_ALIGNMENT_LEFT,room,pixels,part[1])
		origin.x += font.get_string_size(part[0],HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x
