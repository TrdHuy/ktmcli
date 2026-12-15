extends RefCounted

static func intro_scale(view:Vector2) -> float:
	return minf(view.x/2230.0,view.y/1080.0)

static func intro_logo(view:Vector2) -> Rect2:
	var ratio := intro_scale(view)
	return Rect2(view/2-Vector2(165.5,319)*ratio,Vector2(331,278)*ratio)

static func download_track(view:Vector2,offset:float) -> Rect2:
	var ratio := intro_scale(view)
	return Rect2(view/2+Vector2(-578.5,offset-15)*ratio,Vector2(1157,30)*ratio)

static func scale_for(view:Vector2) -> float:
	return minf(view.x/1920.0,view.y/1080.0)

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
