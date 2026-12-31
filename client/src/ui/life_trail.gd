extends RefCounted
# Hoạt ảnh của các thanh máu trên đầu, của mình và của quái (KiemTheMobile#430): mất máu thì đoạn vừa mất hiện màu kem, nán lại rồi rút về; hồi máu
# thì đoạn vừa hồi hiện màu kem rồi được lấp, ruột thanh ngả ngọc rồi về màu cũ; bị chí mạng thì viền thanh lóe sáng.
# Một node vẽ cho mọi thanh, chỉ gồm ô màu phẳng nên cả loạt gộp vào một lệnh vẽ, và nhãn trên đầu không phải vẽ lại. Thanh nào máu đứng yên thì chỉ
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
const LEAST := 2                                             # hồi từng giọt thì không có hoạt ảnh
var layer:Control
var tracks := {}
var moving := []                                             # các thanh đang chạy của khung này
var rows := []                                               # như moving, giữ lại cho paint()
var turn := 0
var calm := false                                            # giảm chuyển động: thanh nằm thẳng ở mức mới, không đoạn kem, không ngả ngọc, không lóe
var seen := 0                                                # số thanh đã touch() trong khung này

# owner: vật đang giữ thanh. Khóa cũ mà vật khác (id hay nhãn được dùng lại) thì bắt đầu từ máu hiện tại, không chạy tiếp máu của vật trước.
# percent: phần trăm đang vẽ trên thanh. Trả true khi thanh này đang chạy và cần place().
func touch(key,owner,percent:float,crit:bool,now:int) -> bool:
	var track = tracks.get(key)
	if track==null or not is_same(track.owner,owner):
		tracks[key] = {"owner":owner,"life":percent,"trail":percent,"gap":0.0,"since":0,"last":now,"healed":-10000,"flash":0,"seen":turn,"box":Rect2(),"busy":false}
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

# box: lòng thanh khi đầy, theo điểm của màn.
func place(key,box:Rect2,now:int):
	var track:Dictionary = tracks[key]
	var step:int = now-track.last
	track.last = now
	track.box = box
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
	for track in rows:
		var box:Rect2 = track.box
		if not box.has_area():
			continue
		var low:float = minf(track.life,track.trail)/100
		var glow:float = 1-pow(clampf((track.last-track.healed)/GLOW,0,1),3)
		if glow>0:
			layer.draw_rect(Rect2(box.position,box.size*Vector2(low,1)),Color(JADE,0.75*glow))
		if track.trail!=track.life:
			layer.draw_rect(Rect2(box.position+Vector2(box.size.x*low,0),box.size*Vector2(absf(track.trail-track.life)/100,1)),TINT)
		if track.last<track.flash:
			var rim := box.grow(2)
			for side in [Rect2(rim.position,Vector2(rim.size.x,2)),Rect2(rim.position+Vector2(0,rim.size.y-2),Vector2(rim.size.x,2)),
					Rect2(rim.position,Vector2(2,rim.size.y)),Rect2(rim.position+Vector2(rim.size.x-2,0),Vector2(2,rim.size.y))]:
				layer.draw_rect(side,EDGE)
