# Nhân vật của mình và của người khác: bảng Nhân vật, dáng đứng xem trước, tổ đội, bang, thư.
extends RefCounted

const Desk = preload("desk.gd")
const Gear = preload("profile_gear.gd")
const Inspection = preload("inspection.gd")
const TeamCards = preload("team_cards.gd")

# Các bảng có hình nhân vật đứng.
const PREVIEWS := ["profile","inspection","team"]

var desk:Desk
var field
# Trang bị đã gửi cho bảng Nhân vật.
var gear := {}
# Chân dung gần nhất có ảnh của nhân vật mình: mã chân dung lạ thì giữ ảnh cũ, đổi nhân vật thì bỏ.
var face := ""
var face_role := -1
# Mã nhân vật xem trước -> thao tác còn chờ hình.
var poses := {}

func _init(shared:Desk):
	desk = shared
	field = shared.field

func handle(op:String,data:Dictionary) -> bool:
	match op:
		"profile":
			if not desk.watching:
				desk.order("profile",data)
			elif desk.playing():
				desk.show("profile",{"attributes":desk.bot_attributes})
		"preview_pose":
			poses[data.model] = data
		_:
			return false
	return true

func forget():
	gear = {}
	poses.clear()

# Bảng chỉ số server vừa gửi. Dòng "allocated" (cộng điểm xong) ui đọc thẳng từ Frame.
func receive_profile():
	var session := desk.session
	for row in session.profiles:
		if row.has("allocated"):
			continue
		if row[2]:
			desk.show("profile",{"attributes":row[1]})
		elif desk.showing("profile"):
			desk.view("profile",{"attributes":row[1]})
	if not desk.showing("profile"):
		return
	var state := Gear.snapshot(session,desk.surface.reserve_gear)
	if gear==state:
		return
	gear = state.duplicate(true)
	var card := Gear.build(state,field.visuals,field.elements,field.items,int(field.female))
	if card:
		describe(card)
		Gear.prepare(card,field.items,desk.item_context())
	desk.view("profile_gear",{"card":card,"state":state})

func describe(card:Dictionary):
	for position in card.gear:
		var item:Dictionary = card.gear[position]
		if field.items.has(str(item[2])):
			card.slots[position] = field.describe_item(item,item[9])

# Dáng đứng của nhân vật xem trước, gửi một lần khi đủ hình.
func pose():
	if not PREVIEWS.any(desk.showing):
		poses.clear()
	for model in poses.keys():
		var wanted:Dictionary = poses[model]
		var key:String = field.wardrobe.select(wanted.skin,wanted.male,0,"NormalStand")
		if key:
			var frames:Array = field.wardrobe.cache[key]
			desk.view("preview_pose",{"model":model,"poses":frames,"glow":field.stage.glow_preview(frames,wanted.get("glow",{}))})
			poses.erase(model)

func team():
	var session := desk.session
	var state:Dictionary = session.team
	if state.is_empty():
		return
	var cards := {}
	if desk.showing("team") or state.get("show_team",false):
		cards = TeamCards.build(state.members,session,field.visuals,field.items,desk.surface.reserve_gear,int(field.female))
	desk.view("team",{"state":state,"cards":cards})

func guild():
	if desk.session.guild:
		var state:Dictionary = desk.session.guild.duplicate()
		if state.has("donated"):
			state.amount = field.tasks.money(state.donated)
		if state.has("info"):
			for key in [7,9,10]:
				state[key] = field.tasks.money(state.info[key])
		desk.view("guild",{"state":state})

func mail():
	if desk.session.mail:
		desk.view("mail",{"state":field.letter(desk.session.mail,desk.item_context())})

# Xem trang bị người khác.
func inspections():
	for update in desk.session.people:
		if update[0] not in [111,50099]:
			continue
		var card:Dictionary = Inspection.build(update[0],update[1],field.visuals,field.elements,field.items)
		if card:
			describe(card)
			Inspection.prepare(card,field.items,desk.item_context())
			desk.show("inspection",{"card":card})

func portrait() -> String:
	var session := desk.session
	if desk.playing():
		if face_role!=session.role:
			face_role = session.role
			face = ""
		var row:Dictionary = field.visuals.portraits.get(str(session.vitals.get("portrait",0)),{})
		face = row.get("SpriteName",face)
	return face

func element_icon() -> String:
	var school:Dictionary = field.visuals.factions.get(str(desk.session.faction),{})
	if school.get("ID",0)==0:
		return ""
	var element:Dictionary = field.elements.get(int(school.Elemental),{})
	return element.icons[1] if element else ""
