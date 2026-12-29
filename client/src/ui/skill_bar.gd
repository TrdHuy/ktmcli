extends Node2D

const Kit = preload("kit.gd")
const CELL := 96
var textures := {}
var cells := []
var keys := []
var aura := {}
var cooldowns := {}
var aura_since := -1
var mode := 0
var directional := false
var clock := 0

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
	var edge := viewport-Vector2(data.margin,0)+Vector2(data.get("skill_shift",Vector2.ZERO))
	var attack := edge-Vector2(160,147)
	for i in keys.size():
		var pos := attack if not i else attack+Vector2.LEFT.rotated((i-1)*0.53)*154
		cells.append([pos,76 if not i else 36])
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
	cells.append([attack+Vector2(99,-108),36])
	var factor := minf(viewport.x/1920.0,viewport.y/1080.0)
	for anchor in [Vector2(63,49),Vector2(148,46),Vector2(225,46)]:
		cells.append([edge-anchor*factor,35*factor])
	if slots:
		arrange(data)
	else:
		queue_redraw()

func at(point:Vector2) -> int:
	for i in cells.size():
		if point.distance_to(cells[i][0])<=cells[i][1]:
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

const ART := ["hud/vong_ky_nang","hud/vong_dang_chon","hud/nen_ky_nang_trong","hud/auto_bat","hud/auto_tat","hud/nut_muc_tieu_quai","hud/nut_doi_muc_tieu"]
const Slot = preload("skill_slot.gd")
const PATIENCE := 1.0                                        # chiêu còn hồi lâu hơn mức này (giây) mới báo là chưa dùng được
const ECHO := 900                                            # chiêu không hồi: đòn đánh ra trong khoảng này sau khi bấm là của nút vừa bấm
var kit = null
var slots := []                                              # cùng thứ tự với cells
var fingers := {}                                            # ngón tay -> nút đang giữ
var tapped := {"slot":-1,"at":-ECHO}
var atlas:Texture2D
var pictures := {}                                           # ô trong ảnh ghép -> hình
var swing := -1.0                                            # phần đã đi của đòn đang đánh, -1 khi không đánh

func dress(next):
	kit = next
	for i in 9:
		var slot := Slot.new()
		slot.kit = kit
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
		elif slots[i].position!=cells[i][0]:
			slots[i].position = cells[i][0]
	for i in keys.size():
		var row:Dictionary = keys[i]
		slots[i].show_look({"picture":disc(row.get("icon",[])),"ring":"hud/vong_ky_nang",
			"extent":124.0 if i==0 else 65.0,"dim":row.get("short",false)})
		var timer:Dictionary = row.get("timer",{"left":0.0,"duration":0.0})
		slots[i].know(row.get("id",-1))
		if timer.duration>0 and timer.left>slots[i].left+0.05:
			slots[i].cast()
		slots[i].cool(timer.left,timer.duration)
	var after := keys.size()                                 # nút vòng sáng, rồi tới nút mục tiêu và hai nút tự đánh
	slots[after].show_look({"picture":disc(aura.get("icon",[])),"extent":62.0,"chosen":aura_since>=0,
		"ring":"hud/vong_dang_chon" if aura_since>=0 else "hud/vong_ky_nang"})
	for i in 3:
		var chosen:bool = mode==after+1+i
		slots[after+1+i].show_look({"picture":kit.image(["hud/nut_doi_muc_tieu" if directional else "hud/nut_muc_tieu_quai","hud/auto_bat" if chosen else "hud/auto_tat"][mini(i,1)]),
			"extent":cells[after+1+i][1]*2.15,"words":["Không" if directional else "Quái","Auto\nTrain","Auto\nPK"][i].split("\n")})
	watch_swing(data)

# Chiêu có hồi thì thấy ngay ở đồng hồ. Chiêu không hồi chỉ biết qua đòn đánh vừa bắt đầu, tính cho nút vừa bấm.
func watch_swing(data:Dictionary):
	var next:float = data.get("fraction",0.0) if data.get("striking",false) else -1.0
	if next>=0 and (swing<0 or next<swing) and clock-tapped.at<ECHO and tapped.slot<keys.size() and keys[tapped.slot] and not keys[tapped.slot].timer.duration:
		slots[tapped.slot].cast()
	swing = next
	if fingers.values().has(tapped.slot):
		tapped.at = clock

func press(finger:int,point:Vector2):
	var index := at(point)
	release(finger)
	if not slots or index<0 or index>=slots.size():
		return
	fingers[finger] = index
	tapped = {"slot":index,"at":clock}
	var row:Dictionary = keys[index] if index<keys.size() else {}
	slots[index].press(not row or not (row.get("short",false) or row.get("blocked",false) or row.timer.left>PATIENCE))

func release(finger:int):
	if fingers.has(finger):
		var index:int = fingers[finger]
		fingers.erase(finger)
		if not fingers.values().has(index):
			slots[index].release()

func rest():
	fingers.clear()
	swing = -1.0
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
		var width := 136.0 if i==0 else 72.0
		icon(keys[i],center,width*(170.0/180 if i==0 else 124.0/134))
		tile(0 if i==0 else 1,center,width)
		if cooldowns.has(i):
			var state:Dictionary = cooldowns[i]
			if state.done>=0:
				tile(9+int((clock-state.done)*15/500.0),center,width)
			else:
				radial(center,width*0.46,state.remaining)
	var point:Vector2 = cells[keys.size()][0]
	tile(2,point,72)
	icon(aura,point,59)
	if aura_since>=0:
		tile(24+int(((clock-aura_since)%2000)*62/2000.0),point,98)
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
