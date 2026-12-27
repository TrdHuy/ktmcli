extends Button

var entry := {}
var frames:Texture2D
var tier := 0
var elapsed := 0.0
var glow_index := 0
var repeating := false
var use_time := -1.0
var use_index := 0
var locked := false
# Viền của bộ Thủy Mặc: món thường, rồi trang bị theo bốn bậc màu của tên món. Hình có góc vát nên phần tô nằm lọt vào trong.
var rims := []:
	set(value):
		rims = value
		if entry and rims:                                   # đổi viền của ô đang có hàng
			edge()
var opened := true:
	set(value):
		opened = value
		queue_redraw()
var type_text := "":
	set(value):
		type_text = value
		queue_redraw()
var quantity := 0
var quantity_visible := false:
	set(value):
		quantity_visible = value
		queue_redraw()

func _ready():
	custom_minimum_size = Vector2(80,80)
	clip_text = true
	expand_icon = true
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Keep the public icon for callers but draw it between the tint and the stars.
	for state in ["normal","hover","hover_pressed","pressed","disabled","focus"]:
		add_theme_color_override("icon_"+state+"_color",Color.TRANSPARENT)
	visibility_changed.connect(restart)
	restart()

static func reward(id:int,count:int,item:Dictionary) -> Dictionary:
	var gear:bool = item.get("IsEquip",false)
	return {"id":id,"name":item.Name,"count":count,"equip":gear,"strong":100 if gear else -1,
		"source":{2:id,9:count,10:1,12:100,13:int(item.get("Series",-1))}}

func preview() -> Dictionary:
	if disabled or locked or not entry.get("source"):
		return {}
	return {"op":"inspect_item","row":entry.source.duplicate(true)}

func refresh_quantity(value:int):
	quantity = value
	quantity_visible = value>1

func play_use():
	if not entry or locked:
		return
	use_time = 0.0
	use_index = 0
	update_animation()
	queue_redraw()

func display(item:Dictionary,textures:Dictionary,animate:bool):
	var same:bool = item.has("id") and item.id==entry.get("id")
	var used:bool = animate and same and item.get("usable",false) and quantity>item.get("count",1)
	entry = item
	frames = textures.get("bag_effects")
	locked = item.get("locked",false)
	disabled = item.is_empty() or locked
	tier = 0
	icon = null
	text = ""
	if disabled:
		refresh_quantity(0)
	else:
		var gear:bool = item.get("equip",item.get("tier",0)>0)
		tier = clampi(item.get("tier",0),0,4) if gear else 0
		refresh_quantity(1 if gear else item.get("count",1))
		var box = item.get("icon")
		if box is Array and box.size()==5 and textures.has("items%d"%int(box[0])):
			var atlas := AtlasTexture.new()
			atlas.atlas = textures["items%d"%int(box[0])]
			atlas.region = Rect2(box[1],box[2],box[3],box[4])
			icon = atlas
		elif box is Texture2D:
			icon = box
		elif item.get("id",1)>0:
			icon = textures.get("item_fallback")
			if not icon:
				text = item.get("name","")
	if rims:
		edge()
	if not animate or not same or disabled:
		use_time = -1
	restart()
	if used:
		play_use()

# Mỗi bậc màu tên trong List_StarLevelStruct gồm bốn mức sao; cam và vàng chung một viền, lớp sáng động phân biệt tiếp.
func rim() -> StyleBox:
	return rims[clampi(ceili(entry.get("units",0)/4.0),1,4) if entry.get("equip",false) and not locked else 0]

func edge():
	for state in ["normal","hover","pressed","disabled"]:
		add_theme_stylebox_override(state,rim())

func restart():
	elapsed = 0
	glow_index = 0
	repeating = false
	if not is_visible_in_tree():
		use_time = -1
	update_animation()
	queue_redraw()

func update_animation():
	set_process(is_visible_in_tree() and frames!=null and (tier>0 or use_time>=0))

func _process(delta:float):
	# Advance at most one sprite per tick, even after a long frame.
	if tier>0:
		elapsed += delta
		var length := 9 if repeating else 10
		if elapsed>=1.0/length:
			elapsed = 0
			glow_index += 1
			if glow_index>=length:
				glow_index = 0
				repeating = true
			queue_redraw()
	if use_time>=0:
		use_time += delta
		if use_time>=1.0/30:
			use_index += 1
			use_time = 0 if use_index<15 else -1
			update_animation()
			queue_redraw()

func label(value:String,y:float,color:Color,align:HorizontalAlignment,inset:float=3,points:int=15):
	var font := get_theme_font("font")
	draw_string_outline(font,Vector2(inset,y),value,align,size.x-inset*2,points,4,Color.BLACK)
	draw_string(font,Vector2(inset,y),value,align,size.x-inset*2,points,color)

static func durability_color(strength:int) -> Color:
	return Color("57ff29" if strength>=70 else ("ffbf29" if strength>=30 else "ff2929"))

func underlay() -> Color:
	if entry.get("blocked",false):
		return Color(1,0,0,0.21176471)
	if entry.get("unbound",false) and not entry.get("equip",tier>0):
		return Color(1,1,1,0.12941177)
	return Color.TRANSPARENT

func _draw():
	var area := Rect2(Vector2.ZERO,size)
	if rims:
		area = area.grow(-size.x*0.075)
	var ratio := minf(size.x,size.y)/120.0
	if frames and text.is_empty() and not has_theme_stylebox_override("normal"):
		draw_texture_rect_region(frames,area,Rect2(0,0,80,80))
	if entry and not locked:
		var tint := underlay()
		if tint.a>0:
			draw_rect(area,tint)
		if icon:
			var extent := icon.get_size()*ratio
			draw_texture_rect(icon,Rect2((size-extent)/2,extent),false)
		if frames and tier>0:
			draw_texture_rect_region(frames,area,Rect2(glow_index*80,tier*80,80,80))
		var strong:int = entry.get("strong",-1)
		var points := maxi(1,roundi((24 if rims else 20)*ratio))      # font của bộ nét nhỏ hơn font cũ cùng cỡ
		if strong!=-1:
			label("%d%%"%strong,size.y-16*ratio,durability_color(strong),HORIZONTAL_ALIGNMENT_RIGHT,13*ratio,points)
		elif quantity_visible:
			label(str(quantity),size.y-16*ratio,Color.WHITE,HORIZONTAL_ALIGNMENT_RIGHT,13*ratio,points)
		if entry.get("duration","")!="":
			label(entry.duration,29*ratio,Color.WHITE,HORIZONTAL_ALIGNMENT_RIGHT,13*ratio,points)
	elif type_text:
		label(type_text,size.y/2+10*ratio,Color.WHITE,HORIZONTAL_ALIGNMENT_CENTER,3,maxi(1,roundi(30*ratio)))
	if frames and (locked or not opened):
		var lock_size := Vector2(48,65)*ratio
		draw_texture_rect_region(frames,Rect2((size-lock_size)/2,lock_size),Rect2(80,0,80,80))
	if frames and use_time>=0:
		draw_texture_rect_region(frames,area,Rect2(use_index*80,400,80,80))
