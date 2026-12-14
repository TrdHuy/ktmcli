extends Control

var title := Label.new()
var info := Label.new()
var close := Button.new()
var go := Button.new()
var x_input := LineEdit.new()
var y_input := LineEdit.new()
var art:Texture2D
var bounds := Rect2()
var world := Vector2.ONE
var hero := Vector2.ZERO
var goal := Vector2(-1,-1)
var locations := {}
var events := []
var map_id := -1
var revision := 0

func _ready():
	hide()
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
	close.pressed.connect(dismiss)

func layout(view:Vector2):
	if size==view:
		return
	size = view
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
		var ratio := minf((size.x-80)/art.get_width(),(size.y-232)/art.get_height())
		var extent := art.get_size()*ratio
		bounds = Rect2(Vector2((size.x-extent.x)/2,82+(size.y-232-extent.y)/2),extent)
	queue_redraw()

func present(data:Dictionary) -> int:
	revision += 1
	map_id = data.id
	locations = data.points
	title.text = data.name
	world = data.world
	hero = data.hero
	goal = Vector2(-1,-1)
	x_input.clear()
	y_input.clear()
	info.text = "Đang tải bản đồ…"
	show()
	queue_redraw()
	return revision

func receive(token:int,texture:Texture2D):
	if token!=revision or not visible:
		return
	art = texture
	info.text = "" if art else "Không thể tải bản đồ."
	fit()
	if art:
		print("PREVIEW_READY ",map_id)

func dismiss():
	revision += 1
	art = null
	events.clear()
	hide()

func project(point:Vector2) -> Vector2:
	var ratio := point/world
	return bounds.position+Vector2(ratio.x,1-ratio.y)*bounds.size

func unproject(point:Vector2) -> Vector2:
	var ratio := (point-bounds.position)/bounds.size
	return world*Vector2(ratio.x,1-ratio.y)

func request(point:Vector2):
	goal = point
	events.append({"op":"navigate_here","map":map_id,"position":point})
	x_input.text = str(int(point.x/20))
	y_input.text = str(int(point.y/20))
	queue_redraw()

func submit():
	var x := x_input.text.strip_edges()
	var y := y_input.text.strip_edges()
	if not x.is_valid_int() or not y.is_valid_int() or x.to_int()< -2147483648 or x.to_int()>2147483647 or y.to_int()< -2147483648 or y.to_int()>2147483647:
		info.text = "Hãy nhập vào đúng định dạng tọa độ X và Y nơi cần đến."
		return
	request(Vector2(x.to_int(),y.to_int())*20)

func _gui_input(event):
	if not art:
		return
	if event is InputEventScreenTouch and event.pressed and bounds.has_point(event.position):
		request(unproject(event.position))
		accept_event()

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("0c141cf5"))
	if not art:
		return
	draw_texture_rect(art,bounds,false)
	for kind in ["portal","npc"]:
		for row in locations.get(kind,[]):
			var where := project(Vector2(row[2],row[3]))
			if not bounds.has_point(where):
				continue
			var color := Color("ffdfa0") if kind=="portal" else Color("a0efb0")
			draw_circle(where,5,color)
			if kind=="portal":
				draw_string(ThemeDB.fallback_font,where+Vector2(8,0),row[1],HORIZONTAL_ALIGNMENT_LEFT,220,17,color)
	var center := project(hero)
	if goal.x>=0 and bounds.has_point(project(goal)):
		draw_line(center,project(goal),Color("f2c357"),2)
		draw_circle(project(goal),9,Color("f35454"))
	draw_circle(center,10,Color("122334"))
	draw_circle(center,7,Color("67edff"))
