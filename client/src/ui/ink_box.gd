extends StyleBox
# Khung 9 mảnh vẽ thu nhỏ: hình trong bộ Thủy Mặc lớn hơn cỡ hiện, còn StyleBoxTexture luôn vẽ lề đúng cỡ gốc.
const SQUEEZE := 2.0                                         # đoạn giữa phải bóp quá mức này thì chỉ lấy một đoạn, bóp cả thì nhòe thành vệt
const SOFT := 0.5
const GRAIN := [0.07,0.92]                                   # phần đặc của hình ruột theo chiều cao, ngoài đó là viền mờ
var picture:Texture2D
var sides := [0,0,0,0]                                       # lề trái, trên, phải, dưới, theo điểm của hình
var glow := [0,0,0,0]                                        # quầng sáng nằm ngoài thân, vẽ tràn ra ngoài ô
var spread := [0,0,0,0]                                     # vẽ rộng hơn ô về bốn phía, theo điểm hiện
var full := 0.0                                              # bề ngang lúc đầy của ruột thanh: ô hẹp hơn thì cắt bớt hình, không bóp
var flipped := false                                         # ruột đầy dần từ phải sang
var frame:StyleBox                                           # khung chứa ruột, và đường viền đầu trái của lòng khung (kit.HOLLOWS). Đầu phải đối xứng
var hollow := []
var cast := []                                               # lưới của lần vẽ trước: màn chính vẽ lại mỗi khung hình mà mức máu ít khi đổi
var whole := false                                           # hình không co giãn được, vẽ nguyên tỉ lệ giữa ô
var ratio := 0.0                                             # tỉ lệ thu của lề. 0: hình chỉ co ngang, thu theo chiều cao ô

var base := Transform2D.IDENTITY                              # phép đặt chỗ của canvas lúc vẽ. Máy vẽ chỉ nhận phép tuyệt đối nên phải biết để ghép vào và trả lại

func _draw(item:RID,rect:Rect2):
	if hollow:
		return pour(item,rect)
	rect = rect.grow_individual(spread[0],spread[1],spread[2],spread[3])
	if rect.size.x<=0:
		return
	var extent:Vector2 = picture.get_size()
	if whole:
		var kept:Vector2 = extent*minf(rect.size.x/extent.x,rect.size.y/extent.y)
		rect = Rect2(rect.position+(rect.size-kept)/2,kept)
	var fit:float = ratio if ratio>0 else rect.size.y/(extent.y-glow[1]-glow[3])
	if full>0:
		var whole := Rect2(rect.end.x-full if flipped else rect.position.x,rect.position.y,full,rect.size.y)
		return cut(item,rect,whole.grow_individual(glow[0]*fit,glow[1]*fit,glow[2]*fit,glow[3]*fit),extent,fit)
	rect = rect.grow_individual(glow[0]*fit,glow[1]*fit,glow[2]*fit,glow[3]*fit)
	if ratio==0 and (rect.size.x/fit-sides[0]-sides[2])*SQUEEZE<extent.x-sides[0]-sides[2]:
		return cut(item,rect,rect,extent,fit)
	var narrow := minf(1.0,rect.size.x/fit/maxf(1.0,sides[0]+sides[2]))        # ô hẹp hơn hai đầu, như thanh máu gần cạn
	RenderingServer.canvas_item_add_set_transform(item,base*Transform2D(0,Vector2.ONE*fit,0,rect.position))
	RenderingServer.canvas_item_add_nine_patch(item,Rect2(Vector2.ZERO,rect.size/fit),Rect2(Vector2.ZERO,extent),picture.get_rid(),
		Vector2(sides[0]*narrow,sides[1]),Vector2(sides[2]*narrow,sides[3]))
	RenderingServer.canvas_item_add_set_transform(item,base)

# Ruột đổ kín lòng khung (KiemTheMobile#425): từng cột (x, mép trên, mép dưới) của phần đang đầy, tính từ góc trên trái của khung. rect là ô ruột
# lúc đó. Mức tính trong lòng khung nên gần cạn vẫn còn thấy ruột.
func columns(rect:Rect2) -> Array:
	var tall:float = rect.size.y+spread[1]+spread[3]
	var shell:Vector2 = frame.picture.get_size()/frame.picture.get_height()
	var side:float = float(frame.sides[0])/frame.picture.get_height()
	var stretch := (full/tall-side*2)/maxf(0.01,shell.x-side*2)       # hoa văn lấn sang đoạn giữa của khung thì giãn theo đoạn đó
	var all := []
	for row in hollow:
		all.append(Vector3(minf(full/2,(minf(row[0],side)+maxf(0,row[0]-side)*stretch)*tall),row[1]*tall,row[2]*tall))
	for i in range(hollow.size()-1,-1,-1):
		all.append(Vector3(full-all[i].x,all[i].y,all[i].z))
	var ends := [all[0].x,all[-1].x]
	ends[0 if flipped else 1] = lerpf(ends[int(flipped)],ends[1-int(flipped)],rect.size.x/(full-spread[0]-spread[2]))
	var result := []
	for i in all.size():
		for edge in ends if i>0 else []:
			if all[i-1].x<edge and edge<all[i].x:
				result.append(all[i-1].lerp(all[i],inverse_lerp(all[i-1].x,all[i].x,edge)))
		if all[i].x>=ends[0] and all[i].x<=ends[1]:
			result.append(all[i])
	return result

# Một lưới cho cả ruột, mép mờ dần nửa điểm để khỏi răng cưa. Hình chỉ lấy đoạn thân, hai đầu vuốt nhọn của nó không khớp lòng khung.
func pour(item:RID,rect:Rect2):
	if rect.size.x<=0:
		return
	if not cast or cast[0]!=rect or cast[1]!=full:
		cast = [rect,full]+mesh(rect)
	if cast[2]:
		RenderingServer.canvas_item_add_triangle_array(item,cast[2],cast[3],cast[4],cast[5],[],[],picture.get_rid())

func mesh(rect:Rect2) -> Array:
	var origin := Vector2(rect.end.x+spread[2]-full if flipped else rect.position.x-spread[0],rect.position.y-spread[1])
	var extent:Vector2 = picture.get_size()
	var top:float = hollow[-1][1]*(rect.size.y+spread[1]+spread[3])
	var bottom:float = hollow[-1][2]*(rect.size.y+spread[1]+spread[3])
	var fit := (bottom-top)/(extent.y*(GRAIN[1]-GRAIN[0]))
	var step:float = (extent.x-sides[0]-sides[2])/full
	if step*fit>SQUEEZE:
		step = 1/fit
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var marks := PackedVector2Array()
	var corners := PackedInt32Array()
	for spot in columns(rect):
		var inner:float = minf(SOFT,(spot.z-spot.y)/2)
		var first := points.size()
		for edge in [[spot.y-SOFT,0.0],[spot.y+inner,1.0],[spot.z-inner,1.0],[spot.z+SOFT,0.0]]:
			points.append(origin+Vector2(spot.x,edge[0]))
			colors.append(Color(1,1,1,edge[1]))
			marks.append(Vector2((sides[0]+spot.x*step)/extent.x,remap(clampf(edge[0],top,bottom),top,bottom,GRAIN[0],GRAIN[1])))
		for j in (3 if first else 0):
			corners.append_array([first+j-4,first+j,first+j-3,first+j,first+j+1,first+j-3])
	return [corners,points,colors,marks]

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
