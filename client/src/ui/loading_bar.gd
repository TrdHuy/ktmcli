extends RefCounted

static func scale_for(view:Vector2) -> float:
	return minf(view.x/2230.0,view.y/1080.0)

static func intro_logo(view:Vector2) -> Rect2:
	var ratio := scale_for(view)
	return Rect2(view/2-Vector2(165.5,319)*ratio,Vector2(331,278)*ratio)

static func download_track(view:Vector2,offset:float) -> Rect2:
	var ratio := scale_for(view)
	return Rect2(view/2+Vector2(-578.5,offset-15)*ratio,Vector2(1157,30)*ratio)

static func place(label:Label,rect:Rect2,points:int,ratio:float,tint:Color=Color.WHITE,align:=HORIZONTAL_ALIGNMENT_CENTER):
	label.add_theme_font_size_override("font_size",maxi(1,roundi(points*ratio)))
	label.add_theme_color_override("font_color",tint)
	label.add_theme_constant_override("outline_size",maxi(1,roundi(3*ratio)))
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.position = rect.position
	label.size = rect.size

static func slider(view:Vector2,y:float,width:float,height:float) -> Rect2:
	var ratio := scale_for(view)
	return Rect2(view/2+Vector2(-width/2,y-height/2)*ratio,Vector2(width,height)*ratio)

static func fill(track:Rect2,inset:float,percent:int) -> Rect2:
	var area := track.grow(-inset)
	area.size.x *= clampi(percent,0,100)/100.0
	return area

static func handle(track:Rect2,width:float,percent:int) -> Rect2:
	return Rect2(track.position+Vector2((track.size.x-width)*clampi(percent,0,100)/100.0,0),Vector2(width,track.size.y))

# Bộ Thủy Mặc (KiemTheMobile#315): khung và ruột là hai hình dài, hai đầu giữ dáng, ruột cắt bớt theo tiến độ.
static func ink(picture:Texture2D) -> StyleBox:
	var box := preload("ink_box.gd").new()
	var height := picture.get_height()
	box.picture = picture
	box.sides = [height*1.12,height/2.0,height*1.12,height/2.0]
	return box

static func draw_ink(canvas:Control,frame:StyleBox,fill:StyleBox,track:Rect2,progress:int):
	canvas.draw_style_box(frame,track)
	var area := track.grow(-track.size.y*0.15)
	fill.full = area.size.x
	area.size.x *= clampi(progress,0,100)/100.0
	if area.has_area():
		canvas.draw_style_box(fill,area)

# Tranh thủy mặc sáng nên chữ trên tranh là chữ mực viền kem.
static func write_ink(label:Label,ratio:float):
	label.add_theme_color_override("font_color",Color("23282d"))
	label.add_theme_color_override("font_outline_color",Color("f6e7c1"))
	label.add_theme_constant_override("outline_size",roundi(9*ratio))

# Hình nền phủ kín màn, cắt bớt cạnh thừa chứ không kéo méo.
static func draw_scene(canvas:Control,picture:Texture2D):
	var extent := picture.get_size()
	var shown := canvas.size*minf(extent.x/canvas.size.x,extent.y/canvas.size.y)
	canvas.draw_texture_rect_region(picture,Rect2(Vector2.ZERO,canvas.size),Rect2((extent-shown)/2,shown))

static func draw_logo(canvas:Control,picture:Texture2D):
	var center := intro_logo(canvas.size).get_center()
	var extent := picture.get_size()*720*scale_for(canvas.size)/picture.get_width()
	canvas.draw_texture_rect(picture,Rect2(center-extent/2,extent),false)

static func draw_bar(canvas:Control,art:Dictionary,track:Rect2,progress:int,show_handle:=true,padded:=true,ratio:=0.0):
	if ratio<=0:
		ratio = scale_for(canvas.size)
	var texture:Texture2D = art.get("map_track")
	if texture:
		canvas.draw_texture_rect(texture,track,false)
	else:
		canvas.draw_rect(track,Color("40382d"))
	var filled := fill(track,5*ratio if padded else 0.0,progress)
	if filled.size.x>0:
		texture = art.get("map_fill")
		if texture:
			canvas.draw_texture_rect(texture,filled,false)
		else:
			canvas.draw_rect(filled,Color("efc56e"))
	if show_handle:
		texture = art.get("map_handle")
		var head := handle(track,32*ratio,progress)
		if texture:
			canvas.draw_texture_rect(texture,head,false)
		else:
			canvas.draw_rect(head,Color("fff2bc"))
