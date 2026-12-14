extends Node2D

var pad = preload("res://gesture.gd").new()
var hero := Vector2(7800,3400)
var armed := true
var striking := false
var action := ""
var age := 0.0
var elapsed := 0.0
var clips: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/actors.json"))
var town: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/town.json"))
var mask := FileAccess.get_file_as_bytes("res://art/land.bin")
var textures := {}
var tiles := {}
var font := ThemeDB.fallback_font
const GOLD := Color("ffdf92")
const INK := Color("14191ce8")

var trial = preload("res://trial.gd").new()
var title := "Thiếu hiệp"
var town_name := "Quảng trường"
var panel:Control
var pack = preload("res://wardrobe.gd").new()
var pad_margin := 0.0
var frozen := false

func _exit_tree():
	if RenderingServer.frame_post_draw.is_connected(trial.frame):
		RenderingServer.frame_post_draw.disconnect(trial.frame)

func report_frame():
	if OS.get_name()=="iOS":
		var marker := FileAccess.open("user://scene-ready.txt",FileAccess.WRITE)
		if marker:
			marker.store_string("VILLAGE_READY")
			marker.close()
	print("VILLAGE_READY ms=",Time.get_ticks_msec())

func _ready():
	add_child(pack)
	if DisplayServer.get_name()!="headless":
		RenderingServer.frame_post_draw.connect(trial.frame)
		RenderingServer.frame_post_draw.connect(report_frame,CONNECT_ONE_SHOT)
	if OS.has_feature("mobile"):
		var screen := DisplayServer.screen_get_size()
		var safe := DisplayServer.get_display_safe_area()
		if safe.size.x>0:
			pad_margin = maxf(safe.position.x,screen.x-safe.end.x)*get_viewport_rect().size.x/screen.x
	if ResourceLoader.exists("res://private/panel.gd"):
		panel = load("res://private/panel.gd").new()
		add_child(panel)

	for key in clips.keys()+["town","Joytick","Joytick_Click","Male_1","Avarta_Class","Background_Level","Bottom_Icon_KyNang","Bottom_Icon_NhanVat"]:
		textures[key] = load("res://art/"+key+".png")
	step(0.0)

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT] and pad:
		pad.clear_motion()

func _unhandled_input(event):
	if frozen:
		return
	if event is InputEventScreenTouch and event.pressed and event.position.distance_to(Vector2(get_viewport_rect().size.x/2,48))<65:
		if not trial.actors:
			trial.begin(1)
		else:
			trial.actors = 0
		return
	match pad.accept(event,get_viewport_rect().size,pad_margin):
		"pulse":
			if not striking:
				striking = true
				age = 0
		"density":
			if not striking:
				armed = not armed

func walkable(p:Vector2) -> bool:
	return p.x>=20 and p.y>=20 and p.x<14880 and p.y<6680 and mask[floori(p.x/20)*1024+floori(p.y/20)]!=0

func step(dt:float):
	elapsed += dt
	age += dt*1000
	var next := "MeleeW" if armed else "Free"
	if striking and action in ["FreeAttack","MeleeWCut"] and age>=clips[action].count*clips[action].period:
		striking = false
	if striking:
		next += "Cut" if armed else "Attack"
	elif pad.intent.length()>0:
		var move:Vector2 = pad.intent*Vector2(1,-1)*dt*325
		var n := maxi(1,ceili(move.length()/5))
		move /= n
		var old := hero
		for i in n:
			if walkable(hero+Vector2(move.x,0)):
				hero.x += move.x
			if walkable(hero+Vector2(0,move.y)):
				hero.y += move.y
		next += "Run" if hero!=old else "NormalStand"
	else:
		next += "NormalStand"
	if next!=action:
		action = next
		age = 0

func _process(delta):
	step(minf(delta,0.1))
	queue_redraw()

func label(s:String,p:Vector2,sz:int,c:Color=Color.WHITE):
	var at := (p-Vector2(300,0)).round()
	draw_string_outline(font,at,s,HORIZONTAL_ALIGNMENT_CENTER,600,sz,5,Color("16120f"))
	draw_string(font,at,s,HORIZONTAL_ALIGNMENT_CENTER,600,sz,c)

func sprite(key:String,p:Vector2,diameter:float):
	draw_texture_rect(textures[key],Rect2(p-Vector2.ONE*diameter/2,Vector2.ONE*diameter),false)

func actor(key:String,pose:Array,p:Vector2,title:String,color:Color):
	draw_set_transform(p,0,Vector2(1,0.32))
	draw_circle(Vector2.ZERO,25,Color(0,0,0,0.32))
	draw_set_transform(Vector2.ZERO)
	var top := -88.0
	for r in pose:
		var size := Vector2(r[2],r[3])
		top = minf(top,r[5])
		draw_texture_rect_region(textures[key],Rect2(p+Vector2(r[4],r[5]),size),Rect2(Vector2(r[0],r[1]),size))
	label(title,p+Vector2(0,top-8),18,color)

func _draw():
	var view := get_viewport_rect().size
	var focus := (view/2+Vector2(0,44)).round()
	var origin := focus-hero.round()*Vector2(1,-1)
	var area := Rect2(Vector2.ZERO,view).grow(120)
	var used := {}
	for y in 4:
		for x in 8:
			var target := Rect2(origin+Vector2(x,-y-1)*2048,Vector2.ONE*2048)
			if area.intersects(target):
				var id := y*8+x+1
				if not tiles.has(id):
					tiles[id] = load("res://art/t%d.webp"%id)
				used[id] = tiles[id]
				draw_texture_rect(tiles[id],target,false)
	tiles = used
	var units := [[focus,null]]
	if trial.actors==50:
		for i in 49:
			var pos := focus + Vector2((i%10-4.5)*106,(floori(i/10.0)-2)*108)
			units.append([pos,i])
	for unit in ([] if trial.actors else town.folks):
		var p := origin+Vector2(unit[1],-unit[2])
		if area.has_point(p):
			units.append([p,unit])
	units.sort_custom(func(a,b): return a[0].y<b[0].y)
	for entry in units:
		var u = entry[1]
		if u is int:
			var anim:Dictionary = clips["MeleeWNormalStand"]
			var f:int = (u%8)*int(anim.count)+(floori(elapsed*10)+u)%int(anim.count)
			actor("MeleeWNormalStand",anim.poses[f],entry[0],"Khách",GOLD)
		elif u==null:
			var clip:Dictionary = clips[action]
			var frame:int = pad.octant*int(clip.count)+floori(age/clip.period)%int(clip.count)
			actor(action,clip.poses[frame],focus,title,Color("a8efff"))
		else:
			actor("town",town.poses[int(u[3])+floori(elapsed*7)%int(u[4])],entry[0],u[0],Color("89ff95"))
	hud(view)

func disc(p:Vector2,r:float):
	draw_circle(p,r,INK,true,-1,true)
	draw_arc(p,r,0,TAU,96,GOLD,2,true)

func hud(view:Vector2):
	draw_set_transform(Vector2(pad_margin,0))
	var face := Vector2(100,78)
	draw_rect(Rect2(100,38,220,83),INK)
	for j in 2:
		draw_rect(Rect2(146,77+20*j,164,14),Color("a43b31") if j==0 else Color("3076ad"))
	label(title,Vector2(231,66),20,GOLD)
	disc(face,56)
	sprite("Avarta_Class",face,111)
	sprite("Male_1",face,106)
	sprite("Background_Level",face+Vector2(33,37),39)
	label("1",face+Vector2(33,43),17)
	draw_set_transform(Vector2.ZERO)
	var middle := Vector2(view.x/2,0)
	draw_rect(Rect2(middle+Vector2(-119,16),Vector2(238,68)),INK)
	label(town_name if not trial.actors else "Đo %d · %d/3"%[trial.actors,trial.window],middle+Vector2(0,45),22,GOLD)
	label("%d  ·  %d"%[int(hero.x/20),int(hero.y/20)],middle+Vector2(0,71),17)
	var base := Vector2(164+pad_margin,view.y-147)
	sprite("Joytick",base,230)
	sprite("Joytick_Click",base+pad.intent*82,95)
	var gear := Vector2(view.x-118-pad_margin,75)
	disc(gear,48)
	sprite("Bottom_Icon_NhanVat",gear,76)
	label("Cất kiếm" if armed else "Rút kiếm",gear+Vector2(0,72),18,GOLD)
	var attack := view-Vector2(160+pad_margin,147)
	disc(attack,68)
	sprite("Bottom_Icon_KyNang",attack,106)
	if striking:
		draw_arc(attack,72,-PI/2,TAU*age/(clips[action].count*clips[action].period)-PI/2,64,Color.WHITE,5,true)
