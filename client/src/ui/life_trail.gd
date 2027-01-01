extends RefCounted
# Hoạt ảnh của các thanh máu trên đầu, của mình và của quái (KiemTheMobile#430): mất máu thì đoạn vừa mất hiện màu kem, nán lại rồi rút về; hồi máu
# thì đoạn vừa hồi hiện màu kem rồi được lấp, ruột thanh ngả ngọc rồi về màu cũ; bị chí mạng thì viền thanh lóe sáng.
# Mọi lớp nằm trọn trong hình của thanh (KiemTheMobile#456). Một node vẽ cho mọi thanh, cả loạt là một lưới màu phẳng nên chỉ tốn một lệnh vẽ, và nhãn trên đầu không phải vẽ lại. Thanh nào máu đứng yên thì chỉ
# tốn một phép so sánh mỗi khung. Mỗi khung gọi touch() cho từng thanh, place() cho thanh touch() trả true, rồi settle(). Node vẽ chỉ tạo khi có thanh
# chạy lần đầu, nằm ngay trên node nhãn đưa vào settle().
const TINT := Color("ffcf9a")
const JADE := Color("d9ffe9")
const EDGE := Color("4dff7e")
const WAIT := 170                                            # mili giây đoạn vừa mất đứng yên
const DRAIN := 420.0                                         # mili giây đoạn vừa mất rút hết
const FILL := 0.012                                          # phần khoảng cách được lấp mỗi mili giây
const GLOW := 600.0                                          # mili giây ruột thanh còn ngả ngọc
const FLASH := 130                                           # mili giây viền lóe
const RIM := 2.0                                             # bề dày viền lóe
const SOFT := 0.5                                            # điểm mờ ở mép
const LEAST := 2                                             # hồi từng giọt thì không có hoạt ảnh
var layer:Control
var tracks := {}
var moving := []                                             # các thanh đang chạy của khung này
var rows := []                                               # như moving, giữ lại cho paint()
var points := PackedVector2Array()                           # lưới của paint()
var colors := PackedColorArray()
var corners := PackedInt32Array()
var turn := 0
var calm := false                                            # giảm chuyển động: thanh nằm thẳng ở mức mới, không đoạn kem, không ngả ngọc, không lóe
var seen := 0                                                # số thanh đã touch() trong khung này

# owner: vật đang giữ thanh. Khóa cũ mà vật khác (id hay nhãn được dùng lại) thì bắt đầu từ máu hiện tại, không chạy tiếp máu của vật trước.
# percent: phần trăm đang vẽ trên thanh. Trả true khi thanh này đang chạy và cần place().
func touch(key,owner,percent:float,crit:bool,now:int) -> bool:
	var track = tracks.get(key)
	if track==null or not is_same(track.owner,owner):
		tracks[key] = {"owner":owner,"life":percent,"trail":percent,"gap":0.0,"since":0,"last":now,"healed":-10000,"flash":0,"seen":turn,"box":Rect2(),"rim":0.0,"edge":PackedVector3Array(),"busy":false}
		seen += 1
		return false
	if track.seen!=turn:
		track.seen = turn
		seen += 1
	if calm:
		track.merge({"life":percent,"trail":percent,"healed":-10000,"flash":0,"busy":false},true)
		return false
	if percent==track.life and not crit and not track.busy:
		return false
	if not track.busy:
		track.busy = true
		track.last = now
	if percent!=track.life:
		if percent<track.life:
			if track.trail<=track.life:
				track.trail = track.life
				track.since = now
			track.gap = track.trail-percent
			track.healed = -10000
		elif percent-track.life<LEAST:
			track.trail = maxf(track.trail,percent)
		else:
			track.healed = now
		track.life = percent
	if crit:
		track.flash = now+FLASH
	if track.trail==track.life and now>=track.flash and now-track.healed>=GLOW:
		track.busy = false
		return false
	return true

# box: lòng thanh khi đầy, theo điểm của màn. rim: bề dày viền của khung, viền lóe không được rộng hơn. edge: đường viền của lòng, từng cột
# (x, mép trên, mép dưới) tính từ góc trên trái của box; rỗng thì lòng là hình chữ nhật.
func place(key,box:Rect2,now:int,rim:float,edge:=PackedVector3Array()):
	var track:Dictionary = tracks[key]
	var step:int = now-track.last
	track.last = now
	track.box = box
	track.rim = minf(RIM,rim)
	track.edge = edge if edge else PackedVector3Array([Vector3(0,0,box.size.y),Vector3(box.size.x,0,box.size.y)])
	if track.trail<track.life:
		track.trail = lerpf(track.life,track.trail,exp(-step*FILL))
	elif now-track.since>=WAIT:
		track.trail = maxf(track.life,track.trail-track.gap*step/DRAIN)
	if absf(track.trail-track.life)*box.size.x<50:
		track.trail = track.life
	moving.append(track)

func settle(below:Node):
	if seen<tracks.size():
		for key in tracks.keys():
			if tracks[key].seen!=turn:
				tracks.erase(key)
	turn += 1
	seen = 0
	if moving and not layer:
		layer = Control.new()
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.draw.connect(paint)
		below.add_sibling(layer)
	if moving or rows:
		layer.visible = not moving.is_empty()
		rows = moving
		moving = []
		layer.queue_redraw()

func paint():
	points.clear()
	colors.clear()
	corners.clear()
	for track in rows:
		if not track.box.has_area():
			continue
		var low:float = minf(track.life,track.trail)/100
		var glow:float = 1-pow(clampf((track.last-track.healed)/GLOW,0,1),3)
		if glow>0:
			pour(track,0,low,Color(JADE,0.75*glow))
		if track.trail!=track.life:
			pour(track,low,maxf(track.life,track.trail)/100,TINT)
		if track.last<track.flash:
			flash(track)
	if corners:
		RenderingServer.canvas_item_add_triangle_array(layer.get_canvas_item(),corners,points,colors)

# Đổ màu phần lòng thanh từ mức from tới mức to. Lòng có đầu vát thì mép mờ dần như hình ruột thanh, để khỏi răng cưa.
func pour(track:Dictionary,from:float,to:float,tint:Color):
	var edge:PackedVector3Array = track.edge
	var left:float = track.box.size.x*from
	var right:float = track.box.size.x*to
	var clear := Color(tint,0)
	var first := true
	for i in range(1,edge.size()):
		var a := edge[i-1]
		var b := edge[i]
		if b.x<=left or a.x>=right:
			continue
		for spot in ([a.lerp(b,maxf(0,inverse_lerp(a.x,b.x,left)))] if first else [])+[a.lerp(b,minf(1,inverse_lerp(a.x,b.x,right)))]:
			var soft := minf(SOFT,(spot.z-spot.y)/2) if edge.size()>2 else 0.0
			strip(track.box.position+Vector2(spot.x,0),[spot.y,spot.y+soft,spot.z-soft,spot.z],[clear,tint,tint,clear],first)
			first = false

# Viền lóe nằm trên viền của khung, ôm theo lòng thanh.
func flash(track:Dictionary):
	var edge:PackedVector3Array = track.edge
	var rim:float = track.rim
	var ends := [edge[0],edge[-1]]
	for side in 2:
		var spot:Vector3 = ends[side]
		var out:float = spot.x+(rim if side else -rim)
		strip(track.box.position+Vector2(out,0),[spot.y,spot.z],[EDGE,EDGE],true)
		strip(track.box.position+Vector2(spot.x,0),[spot.y-rim,spot.z+rim],[EDGE,EDGE],false)
	for side in 2:
		for i in edge.size():
			var spot := edge[i]
			strip(track.box.position+Vector2(spot.x,0),[spot.z,spot.z+rim] if side else [spot.y-rim,spot.y],[EDGE,EDGE],i==0)

# Thêm một cột đỉnh và nối với cột trước, trừ cột mở đầu một dải.
func strip(at:Vector2,heights:Array,tints:Array,opening:bool):
	var n := points.size()
	var tall := heights.size()
	for j in tall:
		points.append(at+Vector2(0,heights[j]))
		colors.append(tints[j])
		if j and not opening:
			corners.append_array([n-tall+j-1,n-tall+j,n+j-1,n-tall+j,n+j,n+j-1])
