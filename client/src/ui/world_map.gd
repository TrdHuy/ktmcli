extends Control

# Logical canvas from the reference prefab, with its origin at bottom left.
const CANVAS := Vector2(1123.1,767.8)
const Spans = preload("name_spans.gd")
const CHIP := Vector2(132,42)                                 # biển tên khu vực
const COLORS := [Color("52ff33"),Color("33beff"),Color("ff66c4"),Color.WHITE]
var catalog := {}
var images := {}
var background := preload("atlas_image.gd").new(true,1.1)
var page := {}
var factor := 1.0
var frame := Rect2()
var events := []
var spots := []
var territory = preload("territories.gd").new()
var land := Button.new()
var selected_node := -1
var legend := ScrollContainer.new()
var guilds := VBoxContainer.new()
var popup := PanelContainer.new()
var detail := Label.new()
var travel := Button.new()
var close_detail := Button.new()
var effects:Texture2D
var dispute := preload("flicker.gd").new()
var back := Button.new()
var cross := Button.new()
var canvas_size := CANVAS
var selected := -1
# Khung dựng từ prefab, null khi dùng kiểu cũ. Có khung thì bảng này chỉ phủ vùng bản đồ và kéo được như Unity.
var window
var scroll := preload("local_scroll.gd").new()
var clipper := Control.new()
var surface := Control.new()
var resting := []                                              # kết quả picks() lúc bản đồ đứng yên

func _ready():
	set_process(false)
	hide()
	clipper.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(clipper)
	surface.mouse_filter = MOUSE_FILTER_IGNORE
	surface.draw.connect(draw_page)
	clipper.add_child(surface)
	add_child(land)
	land.text = "Lãnh thổ"
	land.add_theme_font_size_override("font_size",20)
	land.position = Vector2(380,15)
	land.size = Vector2(158,54)
	land.pressed.connect(query)
	add_child(legend)
	legend.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	legend.add_child(guilds)
	guilds.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	legend.hide()
	add_child(popup)
	popup.hide()
	var column := VBoxContainer.new()
	popup.add_child(column)
	column.add_child(detail)
	detail.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(actions)
	for button in [travel,close_detail]:
		actions.add_child(button)
		button.custom_minimum_size = Vector2(180,54)
		button.add_theme_font_size_override("font_size",20)
	travel.text = "Đi đến"
	travel.pressed.connect(go_to_battle)
	close_detail.text = "Đóng"
	close_detail.pressed.connect(hide_detail)
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.add_theme_font_size_override("font_size",21)
	detail.add_theme_color_override("font_color",Color("ffe19f"))
	add_child(back)
	add_child(cross)
	cross.text = "Liên server"
	cross.size = Vector2(172,54)
	cross.add_theme_font_size_override("font_size",20)
	cross.position = Vector2(190,15)
	cross.pressed.connect(open_cross)
	back.text = "Thế giới"
	back.add_theme_font_size_override("font_size",20)
	back.size = Vector2(152,54)
	back.pressed.connect(open_area.bind(-1))

func repaint():
	queue_redraw()
	surface.queue_redraw()

func dress(frame_view):
	window = frame_view
	if window.kit:
		ink(window.kit)
	clipper.clip_contents = true
	scroll.cover = true
	for node in [back,cross,land]:
		node.modulate = Color.TRANSPARENT
		node.mouse_filter = MOUSE_FILTER_IGNORE

# Hộp thông tin lãnh thổ theo bộ Thủy Mặc. Hình bản đồ và các điểm giữ nguyên.
func ink(kit):
	popup.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var frame_look:StyleBox = kit.box("chung/khung_hop_thoai",0.37)
	frame_look.spread = [16,16,16,24]
	for side in 4:                                           # giữ lề cũ để hai nút đứng yên
		frame_look.set_content_margin(side,popup.get_theme_stylebox("panel").get_margin(side))
	popup.add_theme_stylebox_override("panel",frame_look)
	kit.write(detail,kit.TEXT,24)
	detail.add_theme_constant_override("line_spacing",-4)
	kit.button(travel,"chung/nut_chinh",26)
	kit.button(close_detail,"chung/nut_phu",26,kit.INK)

# Đặt vào vùng bản đồ của tab đang mở.
func place(region:Rect2,list:Rect2,scale_factor:float):
	var fresh := size!=region.size
	position = region.position
	size = region.size
	clipper.size = size
	popup.size = Vector2(minf(620,size.x-32),220)
	popup.position = (size-popup.size)/2
	legend.position = list.position-position
	legend.size = list.size
	scroll.factor = scale_factor
	scroll.frame = Rect2(Vector2.ZERO,size)
	if fresh or not is_equal_approx(factor,scale_factor*scroll.zoom):
		center()

# Mở trang mới thì đưa nơi đang đứng vào giữa khung nhìn, không có thì để góc dưới trái như Unity.
func center():
	var focus := Vector2.ZERO
	for spot in spots:
		if spot.get("id",-1)==catalog.get("current",0) and not spot.has("npc"):
			focus = spot.point
	scroll.center_on(canvas_size,focus,canvas_size)
	follow_scroll()

func follow_scroll():
	factor = scroll.factor*scroll.zoom
	frame = scroll.content
	repaint()

func layout(view:Vector2):
	if window:
		return
	size = view
	surface.size = view
	popup.size = Vector2(minf(620,view.x-32),220)
	popup.position = (view-popup.size)/2
	factor = minf((view.x-80)/canvas_size.x,(view.y-185)/canvas_size.y)
	frame = Rect2((view-canvas_size*factor)/2,canvas_size*factor)
	back.position = Vector2(24,15)
	legend.position = Vector2(16,frame.position.y)
	legend.size = Vector2(clampf(frame.position.x-32,100,260),frame.size.y)
	repaint()

func hide_detail():
	selected_node = -1
	detail.text = ""
	popup.hide()

func go_to_battle():
	if not visible or not popup.visible or selected!=-3:
		return
	var action:Dictionary = territory.travel(selected_node)
	if action:
		events.append(action)
		if action.has("destination"):
			hide_detail()

func clear_territory():
	hide_detail()
	legend.hide()
	for row in guilds.get_children():
		guilds.remove_child(row)
		row.queue_free()
	territory.load_nodes({"maps":{},"colonies":{}},[])
	dispute.stop()
	set_process(window!=null and visible)

func _process(delta:float):
	if dispute.playing:
		dispute.advance(delta)
		repaint()
	if window and scroll.advance(delta):
		follow_scroll()

func dismiss():
	scroll.cancel()
	clear_territory()
	events.clear()
	background.disable()
	images = {}
	catalog = {}
	page = {}
	spots.clear()
	hide()

func display(data:Dictionary,art:Dictionary):
	catalog = data
	images = art
	show()
	open_area(-1)

func bind_background(fallback:Vector2):
	background.enable(images,page.ImageFileName)
	canvas_size = background.extent(fallback)
	scroll.cancel()
	layout(size)

func query():
	selected = -3
	page = {"ImageFileName":"colony-Background"}
	bind_background(Vector2(1659.9,1118.7))
	back.show()
	cross.show()
	land.hide()
	# The static nodes are available before the server replies with ownership.
	populate([],false)
	if window:
		center()
	events.append({"op":"territories"})
	repaint()

func populate(rows:Array,received:=true):
	if selected!=-3 or not visible:
		return
	clear_territory()
	territory.load_nodes(catalog,rows)
	if territory.disputed:
		dispute.play()
		set_process(true)
	for guild in territory.guilds.values():
		var row := HBoxContainer.new()
		guilds.add_child(row)
		var icon := ColorRect.new()
		icon.color = guild.color
		icon.custom_minimum_size = Vector2(18,18)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
		var name_label := Label.new()
		name_label.text = guild.name
		name_label.add_theme_color_override("font_color",guild.color)
		name_label.add_theme_font_size_override("font_size",18)
		name_label.clip_text = true
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		if window and window.kit:
			window.kit.write(name_label,window.kit.TEXT,20,window.kit.shade(guild.color,window.kit.GOLD))
	legend.visible = not territory.guilds.is_empty()
	legend.scroll_vertical = 0
	spots.clear()
	for id in territory.spots:
		spots.append({"point":territory.spots[id].point,"node":id})
	if received:
		print("TERRITORY_MAP ",spots.size())
	repaint()

func open_cross():
	clear_territory()
	land.show()
	selected = -2
	back.show()
	cross.hide()
	page = {"ImageFileName":"CrossServerMap"}
	bind_background(Vector2(1123.1,888.8))
	spots.clear()
	for row in catalog.cross.Maps:
		spots.append({"point":Vector2(row.IconPosX,row.IconPosY),"name":row.MapName,
			"icon":row.IconName,"type":int(row.Type),"id":int(row.NPCMapCode),"npc":int(row.NPCID)})
	print("CROSS_PAGE ",spots.size())
	if window:
		center()
	repaint()

func open_area(id:int):
	clear_territory()
	land.show()
	cross.show()
	page = catalog.atlas.WorldMap if id<0 else {}
	for area in catalog.atlas.Areas:
		if area.ID==id:
			page = area
			break
	selected = id
	back.visible = id>=0
	spots.clear()
	if page.is_empty():
		background.disable()
		repaint()
		return
	bind_background(CANVAS)
	for row in page.get("Areas",[]):
		spots.append({"point":Vector2(row.PosX,row.PosY),"name":row.Name,"area":int(row.ID)})
	for row in page.Places:
		var name:String = catalog.maps.get(str(int(row.MapCode)),{}).get("Name","Chưa rõ")
		spots.append({"point":Vector2(row.IconPosX,row.IconPosY),"name":name,
			"icon":row.IconName,"type":int(row.Type),"id":int(row.MapCode)})
	for row in page.get("WayPorts",[]):
		var name:String = catalog.maps.get(str(int(row.MapCode)),{}).get("Name","Chưa rõ")
		spots.append({"point":Vector2(row.IconPosX,row.IconPosY),"name":"Đến "+name})
	print("WORLD_PAGE ",id," entries=",spots.size())
	if window:
		center()
	repaint()

func project(point:Vector2) -> Vector2:
	return frame.position+Vector2(point.x,canvas_size.y-point.y)*factor

# Hình của một điểm: chấm của thôn, thành hoặc biển tên khu vực.
func shape(item:Dictionary) -> Rect2:
	var span := Vector2.ZERO
	if item.has("area"):
		span = CHIP*factor
	elif item.has("id") and images.get(item.icon):
		span = images[item.icon].get_size()*factor
	return Rect2(project(item.point)-span/2,span)

# Vùng chữ của một điểm có tên.
func lettering(item:Dictionary) -> Rect2:
	var font := ThemeDB.fallback_font
	var pixels := letters()
	var below := 42 if item.has("id") else (9 if item.has("area") else 0)
	var wide := font.get_string_size(item.name,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x
	return Rect2(project(item.point)+Vector2(-wide/2,below*factor-font.get_ascent(pixels)),Vector2(wide,font.get_height(pixels)))

func letters() -> int:
	return maxi(12,roundi(24*factor))

# Tên chạm vào là đi: [vùng chữ, điểm].
func names() -> Array:
	return spots.filter(func(item): return item.has("id")).map(func(item): return [lettering(item),item])

# Các tên đang thấy trên màn, gần nơi đang đứng nhất đứng đầu. Đang kéo hay còn trôi thì giữ kết quả cũ để khung lời đứng yên.
func picks() -> Array:
	if scroll.pointer==-1 and scroll.velocity.is_zero_approx():
		var home := project(standing())
		var rows := names().filter(func(row): return Rect2(Vector2.ZERO,size).intersects(row[0]))
		rows.sort_custom(func(a,b): return home.distance_squared_to(project(a[1].point))<home.distance_squared_to(project(b[1].point)))
		resting = rows.map(func(row): return get_global_transform()*row[0].intersection(Rect2(Vector2.ZERO,size)))
	return resting

# Nơi đang đứng trên trang này. Trang thế giới không có thôn nhỏ thì lấy khu vực chứa nó, không biết nữa thì giữa vùng đang xem.
func standing() -> Vector2:
	for item in spots:
		if item.get("id",-1)==catalog.get("current",0) and not item.has("npc"):
			return item.point
	for area in catalog.atlas.Areas:
		if area.Places.any(func(row): return int(row.MapCode)==catalog.get("current",0)):
			for item in spots:
				if item.get("area",-1)==int(area.ID):
					return item.point
	var middle := (size/2-frame.position)/factor
	return Vector2(middle.x,canvas_size.y-middle.y)

func select_at(point:Vector2):
	var best := (32 if selected==-3 else 48)*factor
	var chosen := {}
	for item in spots:
		var distance := point.distance_to(project(item.point))
		if distance<best and (item.has("area") or item.has("id") or item.has("node")):
			best = distance
			chosen = item
	if not spots.any(func(item): return shape(item).has_point(point)):   # chạm đúng chấm hay biển khu vực thì theo nó, kể cả khi chữ khác đè lên
		var named = Spans.under(names(),point,6*scroll.factor)
		chosen = named if named else chosen
	if chosen.has("node"):
		selected_node = chosen.node
		detail.text = territory.detail(chosen.node)
		popup.show()
		print("TERRITORY_DETAIL ",chosen.node)
	elif chosen.has("area"):
		open_area(chosen.area)
	elif chosen.has("npc"):
		events.append({"op":"world_travel","destination":chosen.id,"npc":chosen.npc})
	elif chosen.has("id"):
		events.append({"op":"world_travel","destination":chosen.id})

func _gui_input(event):
	if window:
		pan(event)
		return
	if event is InputEventScreenTouch and event.pressed and frame.has_point(event.position):
		select_at(event.position)
		accept_event()

# Kéo để xem quanh bản đồ, chạm mà không kéo thì chọn.
func pan(event:InputEvent):
	if event is InputEventScreenTouch:
		if event.pressed:
			scroll.begin(event.index,event.position)
		elif event.index==scroll.pointer and scroll.release(event.index,event.position,event.canceled):
			select_at(event.position)
		accept_event()
	elif event is InputEventScreenDrag and event.index==scroll.pointer:
		scroll.drag(event.index,event.position,get_viewport().get_screen_transform().get_scale())
		follow_scroll()
		accept_event()

func _draw():
	if not window:
		draw_rect(Rect2(Vector2.ZERO,size),Color("0b141d"))

func draw_page():
	if page.is_empty() or not background.texture:
		return
	surface.draw_texture_rect(background.texture,frame,false)
	var font := ThemeDB.fallback_font
	for spot in spots:
		var at := project(spot.point)
		if spot.has("node"):
			draw_node(at,territory.spots[spot.node])
			continue
		var tint := Color("ffdf92")
		var pixels := letters()
		if spot.has("id"):
			tint = COLORS[clampi(spot.type,0,3)]
			var icon:Texture2D = images.get(spot.icon)
			if icon:
				surface.draw_texture_rect(icon,shape(spot),false)
			if not spot.has("npc") and catalog.current==spot.id:
				surface.draw_arc(at,32*factor,0,TAU,40,Color("ffea68"),3,true)
		elif spot.has("area"):
			surface.draw_rect(shape(spot),Color("271a0ed9"))
		var origin := lettering(spot).position+Vector2(0,font.get_ascent(pixels))
		surface.draw_string_outline(font,origin,spot.name,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,5,Color.BLACK)
		surface.draw_string(font,origin,spot.name,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,tint)

func draw_node(at:Vector2,node:Dictionary):
	var kind:int = node.kind
	if kind<0 or kind>=territory.SIZES.size():
		return
	var span:Vector2 = territory.SIZES[kind]*factor
	var rect := Rect2(at+territory.OFFSETS[kind]*factor-span/2,span)
	if kind>=4:
		surface.draw_rect(rect,Color.RED)
	else:
		var icon:Texture2D = images.get("colony-"+territory.ICONS[kind])
		if icon:
			surface.draw_texture_rect(icon,rect,false,node.color)
	if effects and kind in [3,4]:
		# Frame 791-3 in the shared MainUI sheet.
		var radius := Vector2(30,30)*factor
		surface.draw_texture_rect_region(effects,Rect2(at-radius,radius*2),Rect2(160,400,80,80),Color(1,0,0,dispute.alpha))
