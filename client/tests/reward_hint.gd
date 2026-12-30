extends RefCounted

static func run(root,rewards):
	root.add_child(rewards)
	rewards.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	var canvas := Vector2(2230,1080)
	rewards.size = canvas
	var atlas := GradientTexture2D.new()
	rewards.textures = {"Background_bg_thongtin":GradientTexture1D.new(),"items2":atlas}
	var row := {"id":3,"name":"Đá","color":Color.GREEN,"count":2,"icon":[1,5,5,10,10]}
	rewards.push(row,[2,1,2,3,4])
	rewards.push(row)
	rewards._process(0.29)
	assert(rewards.get_child_count()==0)
	rewards._process(0.01+0.001)
	var hint = rewards.get_child(0)
	# Không còn khung nền: chỉ có hình món, tên, gạch nối và số lượng (KiemTheMobile#412).
	assert(hint.get_child_count()==4 and hint.get_child(0)==hint.icon and hint.icon.get_child_count()==0)
	assert(hint.icon.texture.atlas==atlas)
	assert(hint.icon.texture.region==Rect2(1,2,3,4))
	assert(hint.icon.get_minimum_size()==Vector2(3,4))
	assert(hint.image([2,60,60,10,10],rewards.textures)==null)
	assert(hint.get_child(1).text=="Đá" and hint.get_child(1).get_theme_color("font_color")==Color.GREEN)
	assert(hint.get_child(2).text=="-" and hint.get_child(3).text=="SL: 4")
	assert(hint.position+hint.pivot_offset==canvas/2 and hint.scale==Vector2.ONE)
	hint.advance(0.2,canvas)
	assert(hint.offset==Vector2.ZERO)
	hint.advance(0.1,canvas)
	assert(hint.offset==Vector2(0,-50) and hint.scale==Vector2.ONE*1.25)
	hint.advance(0.1,canvas)
	assert(hint.offset==Vector2(0,-100) and hint.scale==Vector2.ONE*1.5)
	hint.advance(0.016,canvas/2)
	assert(hint.scale==Vector2.ONE*0.75)
	hint.advance(0.2,canvas/2)
	assert(hint.position+hint.pivot_offset==canvas/4+Vector2(146.5,125))
	assert(hint.scale==Vector2.ONE*0.375)
	hint.advance(0.2,canvas)
	assert(hint.offset==Vector2(586,600) and hint.zoom==0.0)
	hint.advance(0.016,canvas)
	assert(hint.is_queued_for_deletion())
	row.merge({"icon":[2,6,7,8,9],"count":1},true)
	rewards.push(row,[2,1,2,3,4])
	rewards._process(0.3)
	var later = rewards.get_child(1)
	assert(later.icon.texture.region==Rect2(6,7,8,9))
	assert(later.get_child_count()==2 and later.get_child(1).text=="Đá")
	later.advance(0.2,canvas)
	later.advance(0.24,canvas)
	assert(later.offset.is_equal_approx(Vector2(0,-120)))
	rewards.clear()
	burst(rewards)
	rewards.free()
	print("PASS bare hint, group zoom, pivot, canvas, icon fallback, quantity, slow-frame rise and cleanup")

# Mười món khác nhau tới cùng lúc: món đầu vào túi trong hơn một giây, cả mười trong bốn giây, không quá ba món cùng trên màn.
static func burst(rewards):
	for old in rewards.get_children():
		old.free()
	for id in 10:
		rewards.push({"id":id,"name":str(id),"color":Color.WHITE,"count":1,"icon":[]})
	var first := -1.0
	var last := 0.0
	var most := 0
	for frame in 420:
		rewards._process(1.0/60)
		var flying:Array = rewards.get_children().filter(func(hint): return not hint.is_queued_for_deletion())
		most = maxi(most,flying.size())
		if flying:
			last = (frame+1)/60.0
		if first<0 and rewards.get_child_count() and rewards.get_child(0).is_queued_for_deletion():
			first = (frame+1)/60.0
	assert(first>0 and first<=1.2,"first item takes %.2f s"%first)
	assert(last<=4.2 and rewards.pending.is_empty(),"ten items take %.2f s"%last)
	assert(most<=3,"%d items fly together"%most)
