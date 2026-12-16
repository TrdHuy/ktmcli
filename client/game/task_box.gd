extends RefCounted

const MapPoints = preload("res://game/world/map_points.gd")

# The book uses the selected definition and completion history. The compact
# tracker, in contrast, resolves the next task or the active progress counter.
static func place(code:int,maps:Dictionary,groups:Dictionary) -> String:
	if code<0:
		return groups.get(str(code),{}).get("name","")
	return maps.get(str(code),{}).get("Name","")

static func color(value:String,hex:String) -> String:
	return "<color=#%s>%s</color>"%[hex,value]

static func location(label:String) -> String:
	return " ở "+color(label,"3af23e") if label else ""

static func actor(label:String) -> String:
	return color("["+label+"]","f2e33a")

static func props(codes:String,items:Dictionary) -> String:
	var pieces := PackedStringArray()
	for token in codes.split(",",false):
		var code := token.strip_edges()
		if not code.is_valid_int():
			continue
		var item:Dictionary = items.get(str(int(code)),{})
		if item:
			pieces.append(color("["+item.Name+"]","fffc2e"))
	return ", ".join(pieces)

static func use_target(row:Dictionary,current:int,groups:Dictionary,markers:Dictionary) -> Dictionary:
	var parts:PackedStringArray = row.TargetPos.split("|")
	if parts.size()!=2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return {}
	var grid := Vector2i(int(parts[0]),int(parts[1]))
	var here := int(row.DestMapCode)==current
	if row.DestMapCode<0:
		# JSON map IDs are floats. Unity compares the integer values in MapGroup.Maps.
		var members:Array = groups.get(str(int(row.DestMapCode)),{}).get("maps",[])
		here = members.any(func(code): return int(code)==current)
	if here:
		if grid.x==-1 or grid.y==-1:
			var npcs := MapPoints.positions(markers,"npc")
			if npcs.has(int(row.DestNPC)):
				grid = Vector2i(npcs[int(row.DestNPC)])
		grid = Vector2i(Vector2(grid)/20.0)
	return {"here":here,"grid":grid}

static func context(items:Dictionary,names:Dictionary,maps:Dictionary,groups:Dictionary,current:int,markers:Dictionary) -> Dictionary:
	return {"items":items,"names":names,"maps":maps,"groups":groups,"current":current,
		"npcs":MapPoints.positions(markers,"npc")}

static func objective(tasks,id:int,done:bool,items:Dictionary,names:Dictionary,maps:Dictionary,
		groups:Dictionary,current:int,markers:Dictionary) -> Dictionary:
	var actual := {}
	if tasks.core:
		actual = tasks.core.objective(id,done,context(items,names,maps,groups,current,markers))
		if tasks.mode=="native":
			return actual
	var expected := describe(tasks.definitions[str(id)],done,items,names,maps,groups,current,markers)
	if tasks.core:
		tasks.compare("objective",actual,expected)
	return expected

static func describe(row:Dictionary,done:bool,items:Dictionary,names:Dictionary,maps:Dictionary,
		groups:Dictionary,current:int,markers:Dictionary) -> Dictionary:
	var kind := int(row.TargetType)
	var report := int(row.DestNPC)
	var target := int(row.TargetNPC)
	var dest_map := int(row.DestMapCode)
	var target_map := int(row.TargetMapCode)
	var dest_name:String = names.get(str(report),"")
	var target_name:String = names.get(str(target),"")
	if kind not in [3,4] and not dest_name:
		return {}
	if kind in [1,2,7] and not target_name:
		return {}
	var dest := place(dest_map,maps,groups)
	var area := place(target_map,maps,groups)
	var recipient := actor(dest_name)+location(dest)
	var supplies := props(row.get("PropsName",""),items)
	var quantity := color("%d cái"%row.TargetNum,"2effdc")
	var goal := {"map":dest_map,"id":report,"type":"npc","pickup":false}
	var text := ""
	match kind:
		0,8:
			text = ("Tìm gặp " if kind==0 else "Trả lời câu hỏi của ")+recipient+"."
		1,2,7:
			if done:
				text = ("Báo cáo với " if kind==1 else "Đem giao cho ")+recipient
			else:
				goal = {"map":target_map,"id":target,"type":"gather" if kind==7 else "monster","pickup":false}
				if kind==1:
					text = "Tiêu diệt %s tên %s%s"%[color(str(int(row.TargetNum)),"3af2ec"),actor(target_name),location(area)]
				elif kind==2:
					text = "Tiêu diệt %s%s, đoạt lấy %s %s"%[actor(target_name),location(area),quantity,supplies]
				else:
					text = "Thu thập %s %s%s"%[quantity,supplies,location(area)]
		3,4:
			if done:
				text = "Báo cáo với "+recipient+("." if dest else "")
			elif kind==3:
				text = "Mua "+supplies+(" từ "+actor(target_name) if target_name else "")+location(area)+"."
				if target_name:
					goal.id = target
				else:
					goal = {"map":target_map,"type":"map","id":0} if area else {}
			else:
				var use := use_target(row,current,groups,markers)
				if not use:
					return {}
				text = "Sử dụng "+color(supplies,"f2e33a")
				if use.here:
					var label := (area+" " if area else "")+"(%d, %d)"%[use.grid.x,use.grid.y]
					text += " tại "+color("["+label+"]","3af23e")+"."
				else:
					text += " ở "+color(area,"3af23e")+"."
				goal = {"type":"use","id":report,"map":target_map if area else current,"pickup":false}
				if use.here:
					goal.point = Vector2(use.grid)*20.0
		5,6:
			# The receive-item link only clicks a resident already in the scene.
			if kind==6:
				goal.local_only = true
			text = ("Đem "+supplies+" tới cho " if kind==5 else "Nhận "+supplies+" từ ")+recipient+"."
		9,10,11:
			if done:
				text = ("Báo cáo kết quả với " if kind==9 else "Báo cáo với ")+recipient
			else:
				goal = {}
				if kind==9:
					text = "Gia nhập "+color("một môn phái bất kỳ","f2e33a")
				elif kind==10:
					text = "Chế tạo %s %s."%[quantity,supplies]
				else:
					text = "Cường hóa %s lên cấp %s."%[supplies,color(str(int(row.TargetNum)),"2effdc")]
		_:
			return {}
	return {"text":text,"goal":goal}
