extends StyleBox
# Khung 9 mảnh vẽ thu nhỏ: hình trong bộ Thủy Mặc lớn hơn cỡ hiện, còn StyleBoxTexture luôn vẽ lề đúng cỡ gốc.
var picture:Texture2D
var sides := [0,0,0,0]                                       # lề trái, trên, phải, dưới, theo điểm của hình
var glow := [0,0,0,0]                                        # quầng sáng nằm ngoài thân, vẽ tràn ra ngoài ô
var ratio := 0.0                                             # tỉ lệ thu của lề. 0: hình chỉ co ngang, thu theo chiều cao ô

func _draw(item:RID,rect:Rect2):
	var extent:Vector2 = picture.get_size()
	var fit:float = ratio if ratio>0 else rect.size.y/(extent.y-glow[1]-glow[3])
	rect = rect.grow_individual(glow[0]*fit,glow[1]*fit,glow[2]*fit,glow[3]*fit)
	RenderingServer.canvas_item_add_set_transform(item,Transform2D(0,Vector2.ONE*fit,0,rect.position))
	RenderingServer.canvas_item_add_nine_patch(item,Rect2(Vector2.ZERO,rect.size/fit),Rect2(Vector2.ZERO,extent),picture.get_rid(),
		Vector2(sides[0],sides[1]),Vector2(sides[2],sides[3]))
	RenderingServer.canvas_item_add_set_transform(item,Transform2D.IDENTITY)
