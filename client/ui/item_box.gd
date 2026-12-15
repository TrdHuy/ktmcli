extends Button

var entry := {}
var frames:Texture2D
var tier := 0
var elapsed := 0.0
var use_time := -1.0
var locked := false
var quantity_visible := true

func _ready():
	custom_minimum_size = Vector2(80,80)
	clip_text = true
	expand_icon = true
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	visibility_changed.connect(update_animation)
	set_process(false)

func display(item:Dictionary,textures:Dictionary,animate:bool):
	var used:bool = animate and item.get("usable",false) and entry.get("id",-1)==item.id and entry.get("count",0)>item.count
	if used or item.is_empty() or item.get("id")!=entry.get("id"):
		use_time = 0.0 if used else -1.0
	entry = item
	frames = textures.get("bag_effects")
	tier = item.get("tier",0)
	locked = item.get("locked",false)
	quantity_visible = true
	disabled = item.is_empty() or locked
	icon = null
	text = ""
	if item and not locked:
		var box:Array = item.icon
		if box and textures.has("items%d"%int(box[0])):
			var atlas := AtlasTexture.new()
			atlas.atlas = textures["items%d"%int(box[0])]
			atlas.region = Rect2(box[1],box[2],box[3],box[4])
			icon = atlas
		else:
			text = item.name
	update_animation()
	queue_redraw()

func update_animation():
	set_process(is_visible_in_tree() and frames!=null and (tier>0 or use_time>=0))

func _process(delta:float):
	var last := floori(elapsed*10)
	elapsed = fmod(elapsed+delta,1.0)
	var redraw := tier>0 and last!=floori(elapsed*10)
	if use_time>=0:
		var frame := floori(use_time*30)
		use_time += delta
		redraw = redraw or frame!=floori(use_time*30)
		if use_time>=0.5:
			use_time = -1
			update_animation()
	if redraw:
		queue_redraw()

func label(value:String,y:float,color:Color,align:HorizontalAlignment):
	var font := get_theme_font("font")
	draw_string_outline(font,Vector2(3,y),value,align,size.x-6,15,4,Color.BLACK)
	draw_string(font,Vector2(3,y),value,align,size.x-6,15,color)

func _draw():
	var area := Rect2(Vector2.ZERO,size)
	if frames and locked:
		draw_texture_rect_region(frames,Rect2((size-Vector2(32,42))/2,Vector2(32,42)),Rect2(80,0,80,80))
	if not entry or locked:
		return
	if entry.get("blocked",false):
		draw_rect(area,Color(1,0,0,0.21176471))
	elif entry.get("unbound",false):
		draw_rect(area,Color(1,1,1,0.12941177))
	if frames and tier>0:
		draw_texture_rect_region(frames,area,Rect2(floori(elapsed*10)*80,tier*80,80,80))
	if frames and use_time>=0:
		draw_texture_rect_region(frames,area,Rect2(floori(use_time*30)*80,400,80,80))
	var strong:int = entry.get("strong",-1)
	if strong!=-1:
		var tint := Color("57ff29" if strong>=70 else ("ffbf29" if strong>=30 else "ff2929"))
		label("%d%%"%strong,size.y-5,tint,HORIZONTAL_ALIGNMENT_RIGHT)
	elif quantity_visible and not entry.get("equip",false) and entry.count>1:
		label(str(entry.count),size.y-5,Color.WHITE,HORIZONTAL_ALIGNMENT_RIGHT)
	if entry.get("duration","")!="":
		label(entry.duration,16,Color.WHITE,HORIZONTAL_ALIGNMENT_CENTER)
