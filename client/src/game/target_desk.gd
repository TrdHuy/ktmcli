# Mục tiêu và người xung quanh: chọn người, quét lân cận, nói chuyện với NPC, ghé gian hàng.
extends RefCounted

const Desk = preload("desk.gd")

const SCAN_SECONDS := 1.0
const CHECK_SECONDS := 0.2

var desk:Desk
var field
var pick:RefCounted
var contact = preload("contact_pick.gd").new()
var shortcut = preload("npc_shortcut.gd").new()

# NPC và gian hàng người chơi vừa bấm trên nhãn, dùng một lần trong khung này.
var talk := 0
var stall := 0

# Người mà khung mục tiêu đang vẽ, -1 khi trống. Mất dấu người đó thì bỏ chọn, không quá CHECK_SECONDS một lần.
var shown := -1
var shown_bot := false
var age := CHECK_SECONDS
var near_age := SCAN_SECONDS
var enemy_age := SCAN_SECONDS
var near_open := false
var enemies_shown := false

func _init(shared:Desk,monster_pick:RefCounted):
	desk = shared
	field = shared.field
	pick = monster_pick

func handle(op:String,data:Dictionary) -> bool:
	match op:
		"select_peer":
			if field.players.has(data.role) and field.nearby_ids.has(data.role):
				focus(data.role)
				if data.enemy:
					desk.notice("Chọn mục tiêu %s"%field.nearby_ids[data.role][2])
		"fight":
			if data.get("confirmed"):
				desk.order("fight",data)
			else:
				var question:Dictionary = field.confirm_fight(data)
				if question.has("warning"):
					desk.notice(question.warning)
				else:
					desk.show("confirm",{"prompt":question})
		"talk_npc":
			talk = data.npc
		"visit_stall":
			stall = data.id
		_:
			return false
	return true

func reset():
	shown = -1
	age = CHECK_SECONDS
	near_age = SCAN_SECONDS
	enemy_age = SCAN_SECONDS
	near_open = false
	enemies_shown = false

func clear():
	shown = -1

# Đang tới một NPC: thôi đánh, thôi theo người.
func drop():
	pick.stop()
	field.relations.target = 0
	clear()

func focus(id:int):
	field.ground.mark_target(Time.get_ticks_msec())
	field.sprite_index.marked = id
	field.casting.selected = id if field.players.has(id) else -1
	if field.players.has(id):
		field.auto_target.remember(Time.get_ticks_msec(),id,field.players[id].hp)
	pick.stop()
	field.relations.target = id
	clear()
	age = CHECK_SECONDS
	visit(field.visit_vendor(id))

func visit(route:Dictionary):
	if route.has("seller"):
		desk.order("stall",{"action":7,"id":route.seller})
	elif route.has("path"):
		desk.move(route)
	elif route.has("warning"):
		desk.notice(route.warning)

# Gian hàng vừa bấm, bỏ qua khi không phải lúc.
func visit_picked():
	var id := stall
	stall = 0
	if id and desk.playing() and not field.frozen and not desk.watching:
		visit(field.visit_vendor(id))

func reach_vendor():
	var id:int = field.reached_vendor()
	if id:
		desk.order("stall",{"action":7,"id":id})

# Mã người còn theo được, 0 khi đã mất dấu.
func check_target(id:int,peers:Dictionary,bots:Dictionary,due:bool) -> int:
	if id<=0:
		clear()
		return 0
	var changed := shown!=id
	if changed:
		shown_bot = not peers.has(id)
	var row:Dictionary = bots.get(id,{}) if shown_bot else peers.get(id,{})
	if row.get(1)==id:
		shown = id
	elif changed or due:
		clear()
		return 0
	return id

func scan(delta:float):
	var session := desk.session
	var open := desk.showing("nearby")
	if open and not near_open:
		near_age = SCAN_SECONDS
	near_open = open
	near_age += delta
	enemy_age += delta
	age += delta
	var id:int = field.relations.target
	if id or shown>0:
		var due := age>=CHECK_SECONDS or shown!=id
		if due:
			age = 0.0
		field.relations.target = check_target(id,session.nearby,session.bot_headers,due)
	var scan_near := open and near_age>=SCAN_SECONDS
	var scan_enemies := enemy_age>=SCAN_SECONDS
	if not scan_near and not scan_enemies:
		return
	if scan_near:
		near_age = 0.0
	if scan_enemies:
		enemy_age = 0.0
	var options = session.auto_config.get(1)
	var enabled:bool = options is Dictionary and options.get(16,false)
	if not scan_near and not enabled and not enemies_shown:
		return
	var rules:Dictionary = field.tables.rules.get(str(field.map_id),{})
	var people:Dictionary = field.relations.refresh(session,field.hero,field.players,rules.get("AllowPK",false),
		field.visuals.factions,enabled,scan_near,scan_enemies)
	if people.has("enemies"):
		enemies_shown = not people.enemies.is_empty()
	desk.view("nearby",{"people":people})

func lose():
	field.relations.target = 0
	field.relations.slots.clear()

# Bỏ nút nói chuyện và việc đi tới NPC. Khi xem bot thì approach() không quét lại nên không tự xóa được.
func forget_npc():
	talk = 0
	contact.cancel()
	shortcut.target = {}
	shortcut.approaching = 0

# NPC hoặc điểm thu thập vừa chạm trên cảnh.
func approach():
	if talk:
		contact.cancel()
	if desk.watching:
		return
	var found:Dictionary = contact.step(field,desk.session,Time.get_ticks_msec())
	if found.has("npc") or (found.has("path") and not contact.pending.get("gather",true)):
		drop()
	if found.has("path"):
		desk.move(found)
	elif found.has("collect"):
		desk.order("collect",found)
	elif found.has("npc"):
		desk.order("talk",found)
	elif found.has("warning"):
		desk.notice(found.warning)

# Nút nói chuyện với NPC đứng gần.
func approach_nearest():
	var clicked := talk
	talk = 0
	if desk.watching:
		return
	var found:Dictionary = shortcut.step(field,Time.get_ticks_msec(),clicked,desk.playing(),desk.session.has_stall)
	if found.has("path") or found.has("npc"):
		drop()
	if found.has("path"):
		desk.move(found)
	elif found.has("npc"):
		desk.order("talk",found)
	elif found.has("warning"):
		desk.notice(found.warning)

# Chạm xuống đất.
func walk():
	var route:Dictionary = field.check_ground(Time.get_ticks_msec(),desk.session.has_stall)
	if route.has("path"):
		contact.cancel()
		shortcut.approaching = 0
		pick.stop()
		clear()
		desk.move(route)
	elif route.has("warning"):
		desk.notice(route.warning)
