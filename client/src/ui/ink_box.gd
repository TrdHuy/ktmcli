extends StyleBox
# Khung 9 mảnh vẽ thu nhỏ: hình trong bộ Thủy Mặc lớn hơn cỡ hiện, còn StyleBoxTexture luôn vẽ lề đúng cỡ gốc.
const SQUEEZE := 2.0                                         # đoạn giữa phải bóp quá mức này thì chỉ lấy một đoạn, bóp cả thì nhòe thành vệt
var picture:Texture2D
var sides := [0,0,0,0]                                       # lề trái, trên, phải, dưới, theo điểm của hình
var glow := [0,0,0,0]                                        # quầng sáng nằm ngoài thân, vẽ tràn ra ngoài ô
var spread := [0,0,0,0]                                     # vẽ rộng hơn ô về bốn phía, theo điểm hiện
var full := 0.0                                              # bề ngang lúc đầy của ruột thanh: ô hẹp hơn thì cắt bớt hình, không bóp
var flipped := false                                         # ruột đầy dần từ phải sang
var whole := false                                           # hình không co giãn được, vẽ nguyên tỉ lệ giữa ô
var ratio := 0.0                                             # tỉ lệ thu của lề. 0: hình chỉ co ngang, thu theo chiều cao ô

var base := Transform2D.IDENTITY                              # phép đặt chỗ của canvas lúc vẽ. Máy vẽ chỉ nhận phép tuyệt đối nên phải biết để ghép vào và trả lại

func _draw(item:RID,rect:Rect2):
	rect = rect.grow_individual(spread[0],spread[1],spread[2],spread[3])
	if rect.size.x<=0:
		return
	var extent:Vector2 = picture.get_size()
	if whole:
		var kept:Vector2 = extent*minf(rect.size.x/extent.x,rect.size.y/extent.y)
		rect = Rect2(rect.position+(rect.size-kept)/2,kept)
	var fit:float = ratio if ratio>0 else rect.size.y/(extent.y-glow[1]-glow[3])
	if full>0:
		var whole := Rect2(rect.end.x-full if flipped else rect.position.x,rect.position.y,full,rect.size.y).grow_individual(glow[0]*fit,glow[1]*fit,glow[2]*fit,glow[3]*fit)
		var shown := whole                                   # mức tính trong lòng khung, nên gần cạn vẫn còn thấy ruột
		shown.size.x *= rect.size.x/full
		if flipped:
			shown.position.x = whole.end.x-shown.size.x
		return cut(item,shown,whole,extent,fit)
	rect = rect.grow_individual(glow[0]*fit,glow[1]*fit,glow[2]*fit,glow[3]*fit)
	if ratio==0 and (rect.size.x/fit-sides[0]-sides[2])*SQUEEZE<extent.x-sides[0]-sides[2]:
		return cut(item,rect,rect,extent,fit)
	var narrow := minf(1.0,rect.size.x/fit/maxf(1.0,sides[0]+sides[2]))        # ô hẹp hơn hai đầu, như thanh máu gần cạn
	RenderingServer.canvas_item_add_set_transform(item,base*Transform2D(0,Vector2.ONE*fit,0,rect.position))
	RenderingServer.canvas_item_add_nine_patch(item,Rect2(Vector2.ZERO,rect.size/fit),Rect2(Vector2.ZERO,extent),picture.get_rid(),
		Vector2(sides[0]*narrow,sides[1]),Vector2(sides[2]*narrow,sides[3]))
	RenderingServer.canvas_item_add_set_transform(item,base)

# Ba mảnh trái, giữa, phải của cả hình (whole), mỗi mảnh chỉ vẽ phần nằm trong ô đang hiện (shown).
func cut(item:RID,shown:Rect2,whole:Rect2,extent:Vector2,fit:float):
	var narrow := minf(1.0,whole.size.x/fit/maxf(1.0,sides[0]+sides[2]))
	var left:float = sides[0]*narrow
	var right:float = sides[2]*narrow
	var edges := [whole.position.x,whole.position.x+left*fit,whole.end.x-right*fit,whole.end.x]
	var marks := [0.0,left,extent.x-right,extent.x]
	for i in 3:
		var part := Rect2(edges[i],whole.position.y,maxf(0,edges[i+1]-edges[i]),whole.size.y).intersection(shown)
		if part.size.x>0.01 and part.size.y>0:                # hai đầu vừa chạm nhau thì không còn đoạn giữa
			var step:float = (marks[i+1]-marks[i])/(edges[i+1]-edges[i])
			if step*fit>SQUEEZE:
				step = 1/fit
			RenderingServer.canvas_item_add_texture_rect_region(item,part,picture.get_rid(),
				Rect2(marks[i]+(part.position.x-edges[i])*step,(part.position.y-whole.position.y)/fit,part.size.x*step,part.size.y/fit))
