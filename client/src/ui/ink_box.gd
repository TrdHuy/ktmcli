extends StyleBox
# Khung 9 mảnh vẽ thu nhỏ: hình trong bộ Thủy Mặc lớn hơn cỡ hiện, còn StyleBoxTexture luôn vẽ lề đúng cỡ gốc.
var picture:Texture2D
var sides := [0,0,0,0]                                       # lề trái, trên, phải, dưới, theo điểm của hình
var glow := [0,0,0,0]                                        # quầng sáng nằm ngoài thân, vẽ tràn ra ngoài ô
var spread := [0,0,0,0]                                     # vẽ rộng hơn ô về bốn phía, theo điểm hiện
var whole := false                                           # hình không co giãn được, vẽ nguyên tỉ lệ giữa ô
var ratio := 0.0                                             # tỉ lệ thu của lề. 0: hình chỉ co ngang, thu theo chiều cao ô

func _draw(item:RID,rect:Rect2):
	rect = rect.grow_individual(spread[0],spread[1],spread[2],spread[3])
	if rect.size.x<=0:
		return
	var extent:Vector2 = picture.get_size()
	if whole:
		var kept:Vector2 = extent*minf(rect.size.x/extent.x,rect.size.y/extent.y)
		rect = Rect2(rect.position+(rect.size-kept)/2,kept)
	var fit:float = ratio if ratio>0 else rect.size.y/(extent.y-glow[1]-glow[3])
	rect = rect.grow_individual(glow[0]*fit,glow[1]*fit,glow[2]*fit,glow[3]*fit)
	var narrow := minf(1.0,rect.size.x/fit/maxf(1.0,sides[0]+sides[2]))        # ô hẹp hơn hai đầu, như thanh máu gần cạn
	RenderingServer.canvas_item_add_set_transform(item,Transform2D(0,Vector2.ONE*fit,0,rect.position))
	RenderingServer.canvas_item_add_nine_patch(item,Rect2(Vector2.ZERO,rect.size/fit),Rect2(Vector2.ZERO,extent),picture.get_rid(),
		Vector2(sides[0]*narrow,sides[1]),Vector2(sides[2]*narrow,sides[3]))
	RenderingServer.canvas_item_add_set_transform(item,Transform2D.IDENTITY)
