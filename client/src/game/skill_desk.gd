# Kỹ năng, thanh nút, tự đánh, thuốc nhanh và thiết lập.
extends RefCounted

const Desk = preload("desk.gd")
const Load = preload("contract/load.gd")
const Quickbar = preload("quickbar.gd")
const Consumables = preload("consumables.gd")

var desk:Desk
var field
var pick
var tree = preload("skill_tree.gd").new()
var quick_items = preload("quick_items.gd").new()
var quick_events := []
# Hai ô thuốc nhanh, ô -> mã món. quick_items sửa bảng này, không sửa bảng của Frame; rỗng khi chưa vào game.
var boxes := {}
# Nội dung hai ô thuốc ở khung này, ui vẽ thẳng.
var quick := {}
# Thanh nút của khung vẽ gần nhất: ngón tay bấm vào những gì đang thấy.
var bar := []
var aura := {}
var prices := {}

func _init(shared:Desk,monster_pick:RefCounted):
	desk = shared
	field = shared.field
	pick = monster_pick

func handle(op:String,data:Dictionary) -> bool:
	match op:
		"auto_panel":
			open_auto()
		"save_auto":
			field.update_auto(data.values)
			desk.order("save_auto",data)
			desk.notice("Lưu thiết lập tự đánh thành công!")
		"hotkey":
			assign(data)
		"tree":
			if not desk.watching or data.get("action") in ["open","tab","close","info"]:
				change_tree(data)
		"quick_item":
			quick_events.append(data)
		"settings":
			desk.show("settings",{"values":field.display})
		"save_settings":
			field.apply_display(data.values)
			desk.order("save_settings",{"text":field.display_text()})
			desk.notice("Lưu thiết lập hệ thống thành công!")
		"outfit":
			desk.view("outfit",{"text":"Đang tải…","loading":true})
			desk.ask(Load.Kind.OUTFIT,{})
		_:
			return false
	return true

func outfit_ready(data:Dictionary):
	if data:
		field.equip(data)
		print("OUTFIT_READY")
	desk.view("outfit",{"text":"Đã đổi" if data else "Thử lại","loading":false})

func auto_choices() -> Dictionary:
	return field.auto_choices(desk.context.learned,desk.context.faction,desk.context.route,desk.options)

func open_auto():
	desk.show("auto_panel",{"options":desk.options,"choices":auto_choices()})

func refresh_auto():
	if desk.session.bag_events and desk.showing("auto_panel"):
		open_auto()

func open_hotkeys():
	desk.show("hotkeys",{"bindings":field.bindings(desk.context),"changed":-2})

func assign(data:Dictionary):
	var value := Quickbar.assign(field.sent_bar,desk.context.aura,data.index,data.id)
	if value:
		desk.order("hotkey",value)
		if value.has("keys"):
			field.shortcuts = value["keys"]
			field.sent_bar = Quickbar.saved_slots(field.shortcuts)
			field.arrange_bar()
		if value.has("aura"):
			desk.context.aura = value.aura
	desk.view("hotkeys",{"bindings":field.bindings(desk.context),"changed":data.index})

# Gửi lại khóa vòng sáng đã lưu khi vừa vào map, kể cả "1_0" của Đặt lại, như client Unity.
func restore_aura():
	var parts:PackedStringArray = desk.context.aura.split("_")
	if parts.size()!=2 or not field.spells:
		return
	var id := Quickbar.parsed_key(parts[0])
	if field.spells.skill(id):
		desk.order("hotkey",{"aura":"%d_%d"%[id,int(Quickbar.parsed_key(parts[1])==1)]})

# Bảng kỹ năng

func show_tree(index:=-1,restore:=false):
	desk.show("skills",{"state":tree.view(),"index":index,"restore":restore})

func refresh_tree(index:int):
	var weapon:Dictionary = field.inventory.first(3)
	var category:int = field.items.get(str(weapon.get(2,-1)),{}).get("Category",-1)
	var skills:Dictionary = field.spells.data.skills
	var context := desk.context
	tree.load_rows(field.visuals.factions.get(str(context.faction),{}),context.route,context.level,context.points,
		context.learned,skills,Quickbar.basic(skills,category))
	tree.choose(index)
	show_tree(-1,true)

func watch_tree():
	var session := desk.session
	if desk.playing() and desk.showing("skills") and tree.needs_refresh(session.learned,session.route,session.points):
		refresh_tree(tree.selected)

func change_tree(data:Dictionary):
	var confirmed:bool = data.get("confirmed",false)
	if data.action in ["tab","close"] and tree.added and not confirmed:
		desk.view("skills_confirm",{"intent":data,"group":""})
		return
	match data.action:
		"open":
			refresh_tree(tree.selected if desk.showing("skills") else 0)
		"tab":
			tree.choose(data.index)
			show_tree()
		"close":
			tree.choose(0)
			desk.close("skills")
		"keys":
			open_hotkeys()
		"info":
			var tip:Dictionary = quick_card(data) if data.has("id") else tree.details(data.index,field.spells,field.symbols,
				field.visuals.factions,desk.context.faction)
			if tip:
				tip.main.fallback_icon = field.icons.get("Icon/EquipIcon1.unity3d/hoicham",[])
			desk.show("item",{"card":tip})
		"more","less":
			tree.adjust(data.index,1 if data.action=="more" else -1)
			show_tree(data.index)
		"save":
			if tree.added and tree.route==0 and not confirmed:
				desk.view("skills_confirm",{"intent":data,"group":tree.groups[tree.selected].name})
			elif tree.added:
				desk.order("distribute",tree.order())

# Chi tiết của một kỹ năng ở bảng Thiết Lập Kỹ Năng. Bảng này mở được khi bảng Kỹ Năng chưa nạp, nên lấy thẳng danh sách đã học.
# slot từ 0 là ô đang chọn: khung có thêm nút đặt vào ô đó.
func quick_card(data:Dictionary) -> Dictionary:
	var context := desk.context
	var skill:Dictionary = field.spells.skill(data.id)
	if skill.is_empty():
		return {}
	var row := Quickbar.known(context.learned,data.id)
	var tip := tree.card({"id":data.id,"name":skill.Name,"icon":skill.get("Icon",""),"short":skill.get("ShortDesc",""),
		"level":row.get(3,1)-row.get(9,0),"lent":row.get(9,0),"bonus":row.get(6,0)},context.learned,context.route,field.spells,field.symbols,field.visuals.factions,context.faction)
	if tip and data.slot>=0:
		tip.actions = [{"label":"Đặt vào ô","intent":{"op":"hotkey","index":data.slot,"id":data.id}}]
	return tip

# Thanh nút

# Ghi thêm vào từng nút của thanh: short là thiếu nội lực (hoặc sinh lực, thể lực), blocked là sai vũ khí hay môn phái,
# quiet là chiêu không có tiếng riêng.
func judge(slots:Array) -> Array:
	var session := desk.session
	var equipped:Dictionary = field.inventory.first(3)
	var weapon:Dictionary = {} if equipped.is_empty() else field.items.get(str(equipped[2]),{"unknown":true})
	for slot in slots:
		if slot:
			var skill:Dictionary = field.spells.skill(slot.id)
			slot.blocked = not Quickbar.validate(skill,weapon,session.faction,session.route).is_empty()
			slot.quiet = Quickbar.quiet(skill)
			slot.short = session.vitals.has("values") and not Quickbar.resources(skill,price(slot.id),session.vitals.values).is_empty()
	return slots

# Phần tiêu hao của một chiêu ở cấp đang có. Bảng theo cấp dài nên chỉ dò một lần cho mỗi chiêu và cấp.
func price(id:int) -> Dictionary:
	var learned = desk.session.learned
	for row in (learned if learned is Array else []):
		if row[2]==id:
			var key := Vector2i(id,Quickbar.level(row))
			if not prices.has(key):
				var costs:Dictionary = field.spells.properties(id,key.y)
				prices[key] = {1281:costs[1281]} if costs.has(1281) else {}
			return prices[key]
	return {}

func on_button(slot:int) -> int:
	if slot==5:
		return aura.get("id",-1)
	return bar[slot].get("id",-1) if slot>=0 and slot<bar.size() else -1

func press(action:Dictionary):
	if desk.watching or not action or not field.online or field.frozen or desk.entering:
		return
	if action.has("edit"):
		open_hotkeys()
	elif action.has("settings"):
		open_auto()
	elif action.has("mode"):
		pick.stop()
		field.toggle_combat(action.mode)
	elif action.skill==on_button(action.slot):
		if action.slot==5:
			desk.order("toggle_aura")
		elif action.slot<field.bar.size() and field.bar[action.slot]==action.skill:
			desk.notice(field.queue_cast(action.slot,action.directional))

func advance_buttons(delta:float):
	if not desk.surface.skills_shown or field.frozen:
		field.skill_buttons.fingers.clear()
	for action in field.skill_buttons.advance(delta):
		press(action)

# Thay hai ô thuốc trong auto_config của khung này bằng bản riêng. Các phần khác của auto_config vẫn là của Frame.
func own_boxes():
	var session := desk.session
	if session.phase not in ["playing","loading_region","entering"]:
		boxes = {}
	elif session.auto_config.get(4) is Dictionary:
		if boxes.is_empty():
			boxes = session.auto_config[4].duplicate()
		session.auto_config = session.auto_config.merged({4:boxes},true)

# Nhân vật đã qua lượt đặt thuốc giúp: thuốc hết hay người chơi đổi ô thì không đặt lại.
var potion_offered := {}

# Người mới được thưởng thuốc mà chưa biết hai ô thuốc nhanh (KiemTheMobile#517): chọn giúp bình máu đầu tiên vào ô 1, như khi bấm chọn.
func offer_potion():
	var session := desk.session
	if not Consumables.novice(session) or potion_offered.has(session.role) or not boxes:
		return
	if boxes[1]>0:
		potion_offered[session.role] = true
	elif session.goods is Array:
		for row in session.goods:
			if Consumables.potion(field.items.get(str(int(row[2])),{})):
				potion_offered[session.role] = true
				quick_events.append({"slot":1,"select":row[2],"binding":row.get(10,0)})
				return

# Thuốc nhanh và tự dùng thuốc.
func use_medicine():
	var session := desk.session
	offer_potion()
	var events := quick_events
	quick_events = []
	quick = quick_items.tick(session,field.items,field.icons,field.alive and field.conditions.action_allowed(),events)
	if quick.has("use"):
		desk.order("use_items",{"ids":[quick.use]})
	if quick.has("save"):
		desk.order("save_auto",{"values":quick.save.duplicate(true)})
	desk.notice(quick.get("warning",""))
	var supplies:Dictionary = field.supplies.tick(Time.get_ticks_msec(),session,field.items)
	for ids in supplies.get("uses",[]):
		desk.order("use_items",{"ids":ids})
	for text in supplies.get("messages",[]):
		desk.notice(text)

func rest():
	quick = {}
	quick_events.clear()
	if desk.session.phase in ["roster","disconnected"]:
		quick_items.clear()
