# Đi lại, tư thế, bản đồ và nhiệm vụ: thao tác của người chơi, và nội dung sổ nhiệm vụ, lịch, hai bản đồ.
extends RefCounted

const Desk = preload("desk.gd")
const Load = preload("contract/load.gd")
const Stance = preload("stance.gd")

var desk:Desk
var field

func _init(shared:Desk):
	desk = shared
	field = shared.field

func handle(op:String,data:Dictionary) -> bool:
	match op:
		"navigate_here":
			navigate_here(data)
		"world_travel":
			world_travel(data)
		"chat_route":
			var route:Dictionary = field.navigate_link(data.map,data.position)
			desk.quest_feedback(route)
			follow(route)
		"share_location":
			var share:Dictionary = field.share_location(data.draft,data.limit)
			desk.notice(share.get("warning",""))
			if share.has("token"):
				desk.view("chat_place",{"text":share.token})
		"lock_move":
			field.lock_move = not field.lock_move
			show_lock()
			desk.notice(("Mở" if field.lock_move else "Tắt")+" chức năng dùng JoyStick chỉ đổi hướng nhân vật.")
		"jump","sit":
			var request:Dictionary = Stance.prepare(field,op=="jump",desk.context.get("learned"),field.loot.selling,
				field.is_seated(),field.is_flying())
			if request.has("warning"):
				desk.notice(request.warning)
			elif request:
				desk.order("cast" if op=="jump" else "sit",request)
		"mount":
			var warning:String = field.mount_warning()
			if warning:
				desk.notice(warning)
			else:
				desk.order("mount",data)
		"open_map":
			open_map()
		"open_world":
			desk.ask(Load.Kind.WORLD_ART,{"token":data.token})
		"book":
			desk.show("book",{"rows":field.tasks.chain(0),"side":field.tasks.chain(5)})
		"quest_detail":
			quest_detail(data)
		"abandon":
			if field.tasks.active.any(func(t): return t[1]==data.db and t[2]==data.id):
				desk.order("abandon",data)
		"agenda":
			desk.show("agenda",{"day":field.agenda(data.day,desk.server_ms,desk.item_context())})
		_:
			return false
	return true

func show_lock():
	desk.view("lock_move",{"locked":field.lock_move})

# Đường đi vừa tìm được: báo lỗi, nhờ server chuyển map, hoặc bước đi.
func follow(route:Dictionary):
	if route.has("warning"):
		desk.notice(route.warning)
	elif route.has("goal"):
		desk.order("travel",route)
	elif route.has("path"):
		desk.move(route)

func navigate_here(data:Dictionary):
	var route:Dictionary = field.navigate_here(data.map,data.position,field.loot.selling)
	desk.view("map_note",{"text":route.get("warning","")})
	if route.has("warning"):
		desk.notice(route.warning)
	elif route.has("path"):
		if not field.riding and field.mount_warning().is_empty():
			desk.order("mount")
		desk.move(route)
		print("MAP_ROUTE ",data.map)

func world_travel(data:Dictionary):
	if data.has("activity"):
		var message:String = field.activity_warning(data.activity)
		if message:
			desk.notice(message)
			return
	if data.has("warning"):
		desk.notice(data.warning)
		return
	var contact:bool = data.has("npc")
	if not contact:
		desk.close("local_map")
	var destination:int = data.destination
	var info:Dictionary = field.atlas_data().maps.get(str(destination),{})
	if not info.is_empty() and not contact and not data.has("battle"):
		desk.notice("Dịch chuyển đến %s!"%info.Name)
	var route:Dictionary = field.navigate_contact(destination,data.npc) if contact else field.navigate_map(destination)
	desk.quest_feedback(route)
	advance(route)

# Bước tiếp của hành trình nhiều map: ở đây lời báo có thể đi kèm đường đi, và đường đi được ưu tiên.
func advance(route:Dictionary):
	if route.has("goal"):
		desk.order("travel",route)
	elif route.has("path"):
		desk.move(route)
	elif route.has("warning"):
		desk.notice(route.warning)

# Mã map là token của ảnh: phiếu cũ của cùng map vẫn đúng ảnh.
func open_map():
	if not field.online:
		return
	var data:Dictionary = field.local_map()
	if data.has("warning"):
		desk.notice(data.warning)
	elif data:
		field.pause()
		desk.show("local_map",{"state":data})
		desk.ask(Load.Kind.PREVIEW,{"id":data.id})

func preview_ready(request:Dictionary,data:Dictionary):
	desk.view("map_image",{"token":request.id,"image":data.get("image")})

func world_ready(request:Dictionary,art:Dictionary):
	if desk.showing("local_map"):
		desk.view("world_map",{"token":request.token,"atlas":field.atlas_data(),"art":art})

func quest_detail(data:Dictionary):
	if data.get("mini",false):
		var route:Dictionary = field.follow_mini(data.id,data.db)
		desk.quest_feedback(route)
		follow(route)
	elif not desk.showing("book"):
		return
	elif not data.get("follow",false):
		desk.view("book_detail",{"row":field.book_detail(data.id)})
	elif desk.surface.book_quest==data.id:
		var route:Dictionary = field.follow_book(data.id)
		desk.quest_feedback(route)
		follow(route)

# Server vừa đổi nhiệm vụ.
func quest_news():
	var session := desk.session
	for message in field.quest_updates(session.tasks,session.local_id,session.rate):
		desk.notice(message)
	if session.tasks and desk.showing("book"):
		desk.view("book_status",{"completed":field.tasks.completed})
		if desk.surface.book_quest:
			desk.view("book_detail",{"row":field.book_detail(desk.surface.book_quest)})

func show_dialog():
	if desk.session.dialog:
		# describe_dialog ghi vào bảng nhận được, Frame thì không được sửa.
		desk.show("dialogue",{"state":field.describe_dialog(desk.session.dialog.duplicate())})
