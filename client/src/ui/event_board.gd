extends Control

const Markup = preload("markup.gd")
const Duration = preload("sale_limit.gd")
const Hole = preload("camera_hole.gd")
const SLIDE := 0.2
const SHRINK := 0.82                                         # vừa khoảng giữa cụm nhân vật và cần điều khiển
var panel := Panel.new()
var heading := RichTextLabel.new()
var label := RichTextLabel.new()
var info := VBoxContainer.new()
var scroll := ScrollContainer.new()
var lines := []
var team := Button.new()
var collapse := Button.new()
var expand := Button.new()
var sheet:Texture2D
var streak := preload("streak.gd").new()
var folded := false
var elapsed := SLIDE
var detail := ""
var lift := 0.0
var origin := Vector2.ZERO
var chart = preload("standings.gd").new()
# Prefab upper-right pivots and sizes in the 1080p reference canvas.
const BUTTONS := {
	20:[223,411,117,118,"Tống\nKim","BXHTongKim"],
	50:[213.5,411,141,125,"Chiến\ncông","icon_chiencong"],
	21:[223,411,122,119,"Môn\nphái","Icon_BxhMonphai"],
}
var buttons := {}
var launch:Button:
	get: return buttons.get(match_id,buttons[20])
var events := []
var active := false
var event_enabled := false
var nearby_open := false
var match_id := 0
var seconds := -1
var tick := 0.0

func _ready():
	for id in BUTTONS:
		var button := Button.new()
		buttons[id] = button
		button.focus_mode = FOCUS_NONE
		button.clip_text = true
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.add_theme_font_size_override("font_size",13)
		button.tooltip_text = BUTTONS[id][4].replace("\n"," ")
		button.pressed.connect(request.bind(id))
		add_child(button)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	panel.size = Vector2(450,380)
	place(heading,Rect2(20.75,6.8,408.5,40.4))
	place(label,Rect2(20.75,47.2,408.5,40.4))
	for node in [heading,label]:
		setup_text(node)
		node.autowrap_mode = TextServer.AUTOWRAP_OFF
	heading.add_theme_color_override("default_color",Color("ffc900"))
	place(scroll,Rect2(0,87.57,450,214.63))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.add_child(info)
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation",0)
	place(team,Rect2(125,312.5,200,55))
	place(collapse,Rect2(415,155,70,70))
	place(expand,Rect2(515,155,70,70))
	collapse.pressed.connect(fold)
	expand.pressed.connect(fold)
	team.pressed.connect(open_team)
	panel.visibility_changed.connect(refresh_detail)
	add_child(streak)
	add_child(chart)
	apply_images({})
	reset()

func place(node:Control,rect:Rect2):
	panel.add_child(node)
	node.position = rect.position
	node.size = rect.size

func setup_text(node:RichTextLabel):
	node.bbcode_enabled = true
	node.mouse_filter = MOUSE_FILTER_IGNORE
	node.scroll_active = false
	Markup.resize(node,30)

func art(rect:Rect2) -> AtlasTexture:
	if not sheet:
		return null
	var tile := AtlasTexture.new()
	tile.atlas = sheet
	tile.region = rect
	return tile

func skin(button:Button,rect:Rect2,title:String):
	button.icon = art(rect)
	button.flat = sheet!=null
	button.text = "" if sheet else title
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.focus_mode = FOCUS_NONE
	if sheet:
		button.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	else:
		button.remove_theme_stylebox_override("normal")

# Chữ dưới icon ba bảng xếp hạng, vì bộ Thủy Mặc dùng chung một hình.
const NAMES := {20:"Tống Kim",50:"Chiến công",21:"Môn phái"}
const ART := ["hud/bang_muc","hud/nut_thu_gon","hud/cn_xep_hang","chung/nut_chinh","chung/sao_vang"]
var kit = null
var placed := []                                             # [cỡ màn, bộ hình] của lần xếp nút gần nhất

func dress(next):
	kit = next
	var ink:StyleBox = kit.box("hud/bang_muc",0.9)
	ink.glow = [30,24,30,24]                                 # mép cọ lởm chởm nằm ngoài chữ
	panel.add_theme_stylebox_override("panel",ink)
	panel.self_modulate.a = 0.88
	write(heading,kit.TITLE,36,kit.CREAM)
	write(label,kit.BRIGHT,32,kit.CREAM)
	for node in [heading,label]:                             # font này cao hơn dòng cũ, ô thấp thì mất chân chữ
		node.position.y -= 6
		node.size.y += 12
	team.text = "Tổ đội"
	kit.button(team,"chung/nut_chinh",28)
	for button in [collapse,expand]:
		kit.symbol(button,"hud/nut_thu_gon",66)
	expand.pivot_offset = expand.size/2
	expand.rotation = PI
	for id in buttons:
		kit.symbol(buttons[id],"hud/cn_xep_hang",0)
		buttons[id].expand_icon = true
		var title := Label.new()
		title.text = NAMES[id]
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		buttons[id].add_child(title)
	for line in lines:
		ink_line(line)

func write(node:RichTextLabel,face:String,points:int,color:Color):
	kit.write(node,face,points,color)
	node.add_theme_constant_override("outline_size",6)
	node.add_theme_color_override("font_outline_color",kit.EDGE)

func ink_line(line:Dictionary):
	line.icon.texture = kit.image("chung/sao_vang")
	line.icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	line.row.custom_minimum_size.y = scroll.size.y/4             # vừa đủ bốn dòng, dòng cuối không bị cắt chân chữ
	line.text.size.y = scroll.size.y/4
	line.icon.position.y = (scroll.size.y/4-line.icon.size.y)/2
	write(line.text,kit.BRIGHT,32,kit.CREAM)

func apply_images(images:Dictionary):
	if kit:
		return
	for id in buttons:
		var button:Button = buttons[id]
		button.icon = images.get("event_"+BUTTONS[id][5])
		button.flat = button.icon!=null
		button.text = "" if button.icon else BUTTONS[id][4]
	sheet = images.get("event_board")
	if sheet:
		var style := StyleBoxTexture.new()
		style.texture = sheet
		style.region_rect = Rect2(0,0,434,367)
		panel.add_theme_stylebox_override("panel",style)
	else:
		panel.remove_theme_stylebox_override("panel")
	streak.art(sheet)
	skin(collapse,Rect2(436,244,68,68),"‹")
	skin(expand,Rect2(506,244,68,68),"›")
	skin(team,Rect2(576,244,193,53),"Tổ đội")
	for line in lines:
		line.icon.texture = art(Rect2(771,244,17,20))

func open_team():
	if panel.visible and not folded:
		events.append({"op":"team","action":"info","other":-1})

func content(rows:Array):
	while lines.size()<rows.size():
		var row := Control.new()
		row.custom_minimum_size = Vector2(450,57.567)
		row.mouse_filter = MOUSE_FILTER_IGNORE
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		icon.position = Vector2(50,18.3)
		icon.size = Vector2(18,21)
		icon.texture = art(Rect2(771,244,17,20))
		row.add_child(icon)
		var text := RichTextLabel.new()
		setup_text(text)
		text.position = Vector2(80,0)
		text.size = Vector2(350,57.567)
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(text)
		info.add_child(row)
		lines.append({"row":row,"icon":icon,"text":text})
		if kit:
			ink_line(lines[-1])
	for i in lines.size():
		lines[i].row.visible = i<rows.size()
		if i<rows.size():
			lines[i].text.text = Markup.colors(rows[i])

func request(id:int):
	if buttons[id].visible:
		events.append({"op":"standings","event":id})

func sync_nearby(open:bool):
	# Initial visibility belongs to the map. Closing Nearby restores the
	# latest event state, even if it was received in another region.
	if nearby_open and not open:
		active = event_enabled
	nearby_open = open
	panel.visible = active and not open

func reset():
	nearby_open = false
	for button in buttons.values():
		button.hide()
	chart.reset()
	events.clear()
	active = false
	match_id = 0
	seconds = -1
	panel.hide()
	streak.hide()
	elapsed = SLIDE
	position_panel()

func enter_map(map_id:int):
	reset()
	active = map_id==304
	panel.visible = active

func layout(view:Vector2,holes:=[]):
	var ratio := view.y/1080.0
	if placed!=[view,kit]:
		placed = [view,kit]
		place_buttons(view,ratio)
	chart.position = (view-chart.size)/2
	size = view
	var factor := minf(ratio,view.x/2230.0)
	panel.scale = Vector2.ONE*factor*SHRINK
	origin = Vector2(0,(294-lift)*factor)             # chỗ của bảng nhiệm vụ, bảng đó ẩn trong lúc này
	origin.x = Hole.from_left(Rect2(origin,panel.size*panel.scale),holes)
	position_panel()
	streak.scale = Vector2.ONE*factor
	streak.position = Vector2(view.x,0)-Vector2(714,-289)*factor

# Ghi đè phông làm chữ bị đo lại, nên chỉ chạy khi đổi cỡ màn hoặc bộ hình: layout() chạy mỗi khung.
func place_buttons(view:Vector2,ratio:float):
	for id in buttons:
		var box:Array = BUTTONS[id]
		var button:Button = buttons[id]
		button.size = Vector2(box[2],box[3])*ratio
		button.position = Vector2(view.x,0)+Vector2(-box[0],box[1])*ratio-button.size*Vector2(1,0)
		if kit:
			var title:Label = button.get_child(0)
			title.size = Vector2(button.size.x*1.5,0)
			title.position = Vector2(-button.size.x*0.25,button.size.y*0.82)
			kit.caption(title,roundi(27*ratio),kit.CREAM,kit.TITLE)

func position_panel():
	var part := elapsed/SLIDE
	panel.position = origin-Vector2(490*panel.scale.x*(part if folded else 1-part),0)
	collapse.visible = not folded and elapsed>=SLIDE
	expand.visible = folded and elapsed>=SLIDE

func fold():
	if elapsed<SLIDE:
		return
	folded = not folded
	elapsed = 0
	position_panel()

func accept(code:int,row:Dictionary) -> String:
	if code in [50064,50081,50124,26]:
		return chart.receive(code,row)
	match code:
		50063:
			match_id = row[1]
			event_enabled = row[2]==1
			active = event_enabled
			if buttons.has(match_id):
				buttons[match_id].visible = active
			panel.visible = active
			if active:
				heading.text = ""
				detail = ""
				content([])
				refresh_detail()
		50061:
			heading.text = Markup.colors(row[1] if row[1] else "")
			content(row[3] if row[3] is Array else [])
			detail = row[2] if row[2] else ""
			refresh_detail()
		50062:
			streak.announce(row[1])
	return ""

func refresh_detail():
	seconds = -1
	tick = 0
	if not panel.visible:
		elapsed = SLIDE
		position_panel()
		return
	if not detail.contains("TIME"):
		label.text = Markup.colors(detail)
		return
	var value := detail.get_slice("|",1).strip_edges()
	if value.is_valid_int() and value.to_int()>=0 and value.to_int()<=2147483647:
		seconds = value.to_int()
		countdown()

func countdown():
	label.text = "Thời gian: [color=green]%s[/color]"%Duration.duration(seconds)

func _process(dt:float):
	if elapsed<SLIDE:
		elapsed = minf(elapsed+dt,SLIDE)
		position_panel()
	if active and seconds>0:
		tick += dt
		if tick>=1:
			seconds = maxi(0,seconds-floori(tick))
			tick -= floorf(tick)
			countdown()
	streak.advance(dt)
