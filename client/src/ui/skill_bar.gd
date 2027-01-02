extends Node2D

const Kit = preload("kit.gd")
const CELL := 96
# Bố cục theo khung 2230x1080, tính từ góc dưới phải của vùng an toàn.
const HUB := Vector2(278,221)                                # tâm nút đánh. Trùng ATTACK của game/pad.gd
const HUB_REACH := 114.0
const ARC := 250.0                                           # bốn nút phụ và nút khinh công (bottom_bar.gd) nằm trên một cung quanh nút đánh
const STEP := 0.61                                           # góc giữa hai nút cạnh nhau, đo từ hướng ngang trái
const REACH := 70.0
const OUTER := 380.0                                         # cung ngoài: tự đánh, lên ngựa (bottom_bar.gd), rồi vòng sáng
const OUTER_FROM := 0.05
const OUTER_STEP := 0.42
const AURA_SIDE := 112.0                                     # nút thoi vòng sáng, chỉ có khi đã đặt vòng sáng (KiemTheMobile#509)
const AURA_REACH := 54.0
const COLUMN := 78.0                                         # cột nút chọn mục tiêu, Auto Train, Auto PK từ dưới lên
const ROWS := [58.0,160.0,262.0]
const FACE := Vector2(146,74)                                # cỡ vẽ của nút chữ nhật, thu lại còn PLATE cho vừa cột
const PLATE := FACE*94/146
var textures := {}
var cells := []
var keys := []
var aura := {}
var cooldowns := {}
var aura_since := -1
var mode := 0
var directional := false
var clock := 0
var factor := 1.0

func refresh(data:Dictionary,images:Dictionary,viewport:Vector2,now:int):
	textures = images
	clock = now
	mode = data.get("skill_mode",0)
	directional = data.get("directional",false)
	keys = data.get("bar",[])
	cells.clear()
	if not keys:
		cooldowns.clear()
		aura_since = -1
		rest()
		hide()
		return
	show()
	factor = minf(viewport.x/2230.0,viewport.y/1080.0)
	var shift:Vector2 = data.get("skill_shift",Vector2.ZERO)
	var edge := viewport-Vector2(data.margin,0)+shift
	var attack := hub(viewport,data.margin)+shift
	for i in keys.size():
		cells.append([attack,HUB_REACH*factor] if not i else [attack+inner(i-1)*factor,REACH*factor])
		if not keys[i]:
			cooldowns.erase(i)
			continue
		var skill:int = keys[i].id
		var timer:Dictionary = keys[i].timer
		if timer.duration>0 and timer.left>0:
			cooldowns[i] = {"id":skill,"remaining":clampf(timer.left/timer.duration,0,1),"done":-1}
		elif cooldowns.has(i):
			var state:Dictionary = cooldowns[i]
			if state.id!=skill or (state.done>=0 and now-state.done>=500):
				cooldowns.erase(i)
			elif state.done<0:
				state.remaining = 0
				state.done = now
	var next:Dictionary = data.get("aura",{})
	if not next.get("active",false):
		aura_since = -1
	elif aura_since<0 or next.get("id")!=aura.get("id"):
		aura_since = now
	aura = next
	# Chưa đặt vòng sáng thì ô này không hiện, không nhận chạm, nhưng vẫn giữ chỗ để số ô không đổi.
	cells.append([attack+outer(2)*factor,AURA_REACH*factor if has_aura() else -1.0])
	for y in ROWS:
		var center := edge-Vector2(COLUMN,y)*factor
		var touch := Vector2(PLATE.x+6,ROWS[1]-ROWS[0]-6)*factor    # vùng chạm rộng hơn hình, chừa chỗ cho nút khinh công ở trên
		cells.append([center,PLATE.y/2*factor,Rect2(center-touch/2,touch)])
	if slots:
		arrange(data)
	else:
		queue_redraw()

static func hub(view:Vector2,margin:float) -> Vector2:
	return view-Vector2(margin,0)-HUB*minf(view.x/2230.0,view.y/1080.0)

func has_aura() -> bool:
	return aura.get("id",0)>0

# Chỗ thứ place trên cung trong và cung ngoài, tính từ tâm nút đánh, theo khung 2230x1080.
static func inner(place:int) -> Vector2:
	return Vector2.LEFT.rotated(place*STEP)*ARC

static func outer(place:int) -> Vector2:
	return Vector2.LEFT.rotated(OUTER_FROM+place*OUTER_STEP)*OUTER

func at(point:Vector2) -> int:
	for i in cells.size():
		if cells[i][2].has_point(point) if cells[i].size()>2 else point.distance_to(cells[i][0])<=cells[i][1]:
			return i
	return -1

func tile(index:int,center:Vector2,diameter:float):
	if not textures.has("skill_bar"):
		if index<9:
			draw_circle(center,diameter/2,Color("14191ce8"))
		return
	var region := Rect2(index%10*CELL,floori(index/10.0)*CELL,CELL,CELL)
	draw_texture_rect_region(textures.skill_bar,Rect2(center-Vector2.ONE*diameter/2,Vector2.ONE*diameter),region)

func icon(row:Dictionary,center:Vector2,width:float):
	var picture := Kit.skill(textures,row.get("icon",[]))
	if picture:
		draw_texture_rect(picture,Rect2(center-Vector2.ONE*width/2,Vector2.ONE*width),false)

const ART := ["hud/vong_ky_nang","hud/vong_dang_chon","hud/nen_ky_nang_trong","hud/nut_muc_tieu_quai","hud/nut_doi_muc_tieu","hud/nut_auto","hud/nut_pk",
	"chung/nut_nho","chung/nut_chinh"]
const Slot = preload("skill_slot.gd")
const PATIENCE := 1.0                                        # chiêu còn hồi lâu hơn mức này (giây) mới báo là chưa dùng được
var kit = null
var clicks = null                                            # button_audio.gd: báo tên tiếng, xin rung, hiệu ứng của nút chữ nhật
var slots := []                                              # cùng thứ tự với cells
var fingers := {}                                            # ngón tay -> nút đang giữ
const ECHO := 900                                            # tin ra chiêu tới trong khoảng này sau khi bấm là của nút vừa bấm
var tapped := {"slot":-1,"at":-ECHO,"heard":true}          # heard: cú bấm này đã có tiếng ra chiêu, giữ tiếp thì im
var atlas:Texture2D
var pictures := {}                                           # ô trong ảnh ghép -> hình
var plates := []                                             # nền nút chữ nhật lúc tắt và lúc bật
var badges := []                                             # hình trên nút mục tiêu, Auto Train, Auto PK
var ring := "hud/vong_ky_nang"                               # vòng của các nút nhỏ

func dress(next):
	kit = next
	plates = [kit.box("chung/nut_nho",0.3),kit.box("chung/nut_chinh")]
	for pair in [["hud/bt_quai","hud/nut_muc_tieu_quai"],["hud/bt_auto_train","hud/nut_auto"],["hud/bt_auto_pk","hud/nut_pk"]]:
		badges.append(kit.image(pair[0] if kit.ready([pair[0]]) else pair[1]))
	if kit.ready(["hud/vong_phu"]):
		ring = "hud/vong_phu"
	for i in 9:
		var slot := Slot.new(kit,clicks,i)
		add_child(slot)
		slots.append(slot)

# Gói không có icon mới thì Kit.skill() cắt hình cũ thành một đối tượng mới mỗi lần hỏi, nên giữ lại để biết hình không đổi.
func disc(box:Array) -> Texture2D:
	if atlas!=textures.get("skill_icons"):
		atlas = textures.get("skill_icons")
		pictures.clear()
	if not pictures.has(box):
		var picture := Kit.skill(textures,box)
		pictures[box] = picture if picture else kit.image("hud/nen_ky_nang_trong")
	return pictures[box]

# Nút theo bộ mới: mỗi nút một node, chỉ vẽ lại khi nội dung đổi.
func arrange(data:Dictionary):
	for i in slots.size():
		if i>=cells.size():
			slots[i].hide()
			continue
		var zoom := factor*(PLATE.x/FACE.x if cells[i].size()>2 else 1.0)
		if slots[i].position!=cells[i][0] or slots[i].scale.x!=zoom:
			slots[i].position = cells[i][0]
			slots[i].scale = Vector2.ONE*zoom
			slots[i].moved()
	for i in keys.size():
		var row:Dictionary = keys[i]
		slots[i].show_look({"picture":disc(row.get("icon",[])),"ring":"hud/vong_ky_nang" if i==0 else ring,
			"extent":196.0 if i==0 else 108.0,"dim":row.get("short",false)})
		var timer:Dictionary = row.get("timer",{"left":0.0,"duration":0.0})
		slots[i].know(row.get("id",-1))
		if timer.duration>0 and timer.left>slots[i].left+0.05:
			slots[i].cast()
		slots[i].cool(timer.left,timer.duration)
	var after := keys.size()                                 # nút vòng sáng, rồi tới nút mục tiêu và hai nút tự đánh
	if has_aura():
		slots[after].show_look({"picture":disc(aura.get("icon",[])),"extent":62.0,"chosen":aura_since>=0,
			"ring":"hud/vong_dang_chon" if aura_since>=0 else ring,"frame":AURA_SIDE})
	else:
		slots[after].reset()
	for i in 3:
		var chosen:bool = mode==after+1+i
		slots[after+1+i].show_look({"picture":kit.image("hud/nut_doi_muc_tieu") if i==0 and directional else badges[i],"extent":FACE.y,
			"plate":plates[int(chosen)],"chosen":chosen,"badge":88.0 if i==0 else 54.0,"words":["Không" if directional else "Quái","Auto\nTrain","Auto\nPK"][i].split("\n")})
	if fingers.values().has(tapped.slot):                    # còn giữ thì vẫn là cú bấm đó
		tapped.at = clock

# Mình vừa ra chiêu này: bấm tay, giữ nút, tự đánh hay bot đánh đều qua đây (KiemTheMobile#432). Chiêu có hồi thì đồng hồ đã báo.
func strike(skill:int):
	for i in mini(keys.size(),slots.size()):
		if keys[i] and keys[i].id==skill and not keys[i].timer.duration:
			slots[i].strike()

func press(finger:int,point:Vector2):
	var index := at(point)
	release(finger)
	if not slots or index<0 or index>=slots.size():
		return
	var again:bool = fingers.values().has(index)
	fingers[finger] = index
	if again:                                                # ngón khác đang giữ nút này, game cũng bỏ qua
		return
	tapped = {"slot":index,"at":clock,"heard":false}
	var row:Dictionary = keys[index] if index<keys.size() else {}
	var usable:bool = not row or not (row.get("short",false) or row.get("blocked",false) or row.timer.left>PATIENCE)
	slots[index].press(usable,point)
	if index==keys.size() and aura.get("id",0)>0:
		clicks.tap("bat")
	elif row and usable:                                     # nút chữ nhật tự xin rung, ô trống thì không
		clicks.buzz = clicks.table.chung.rung_ms

# point là chỗ nhấc ngón tay, INF khi cú chạm bị hủy.
func release(finger:int,point:=Vector2.INF):
	if fingers.has(finger):
		var index:int = fingers[finger]
		fingers.erase(finger)
		if not fingers.values().has(index):
			slots[index].release(at(point)==index)

# Server vừa cho mình ra chiêu này. Chỉ lần đầu sau cú bấm mới có tiếng: tự đánh và giữ nút thì im.
func accept(skill:int):
	var index:int = tapped.slot
	if tapped.heard or index>=keys.size() or not keys[index] or keys[index].id!=skill or clock-tapped.at>=ECHO:
		return
	tapped.heard = true
	slots[index].asked = true
	if keys[index].get("quiet",false):
		clicks.say(clicks.table.ky_nang.am_ra_chieu)

func rest():
	for finger in fingers.keys():
		release(finger)
	tapped.heard = true
	for slot in slots:
		slot.reset()

func radial(center:Vector2,radius:float,value:float):
	if value>=1.0:
		draw_circle(center,radius,Color(0,0,0,0.7647))
	elif value>0:
		var points := PackedVector2Array([center])
		var count := maxi(2,ceili(value*64))
		for i in count+1:
			points.append(center+Vector2.UP.rotated(-TAU*value*i/count)*radius)
		draw_colored_polygon(points,Color(0,0,0,0.7647))

func _draw():
	if slots or not cells:
		return
	for i in keys.size():
		var center:Vector2 = cells[i][0]
		var width := (204.0 if i==0 else 116.0)*factor
		icon(keys[i],center,width*(170.0/180 if i==0 else 124.0/134))
		tile(0 if i==0 else 1,center,width)
		if cooldowns.has(i):
			var state:Dictionary = cooldowns[i]
			if state.done>=0:
				tile(9+int((clock-state.done)*15/500.0),center,width)
			else:
				radial(center,width*0.46,state.remaining)
	var point:Vector2 = cells[keys.size()][0]
	if has_aura():
		tile(2,point,100*factor)
		icon(aura,point,82*factor)
	if aura_since>=0:
		tile(24+int(((clock-aura_since)%2000)*62/2000.0),point,136*factor)
	for i in range(keys.size()+1,cells.size()):
		var anchor:Vector2 = cells[i][0]
		var radius:float = cells[i][1]
		var offset:int = i-keys.size()-1
		if offset==0:
			tile(7+int(directional),anchor,radius*2.1)
		else:
			tile(3+(offset-1)*2+int(mode==i),anchor,radius*2)
		if offset==0 or not textures.has("skill_bar"):
			var text := ("Không" if directional else "Quái") if not offset else ("Auto" if offset==1 else "PK")
			draw_string(ThemeDB.fallback_font,anchor+Vector2(-radius,radius*0.22),text,HORIZONTAL_ALIGNMENT_CENTER,radius*2,maxi(10,int(radius*0.55)))
