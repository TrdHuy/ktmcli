# Hoạt động: đoán vỏ sò, vòng quay thưởng, cầu nguyện, vượt ải và quà tải bản đồ.
extends RefCounted

const Desk = preload("desk.gd")
const Load = preload("contract/load.gd")
const Bag = preload("bag_items.gd")
const SHELL_ITEM := 746

var desk:Desk
var field
var shells = preload("shells.gd").new()
var shell_count := 0
var prizes = preload("prize_draw.gd").new()
var prayer = preload("prayer.gd").new()
var prayer_data := {}

# Quà tải bản đồ. epoch đổi thì danh sách đang hỏi đã cũ. missing là số map còn phải tải, -1 khi không có quà.
var epoch := 0
var missing := -1
# Đang chờ danh sách bản đồ còn thiếu.
var listing := false
var download:Load
var reported := []

func _init(shared:Desk):
	desk = shared
	field = shared.field

func handle(op:String,data:Dictionary) -> bool:
	match op:
		"shells":
			var packet:Dictionary = shells.request(data.action,data.bet)
			if packet:
				desk.order("shells",packet)
				if packet.action:
					show_shells(false)
			else:
				desk.notice(shells.warning)
		"draw":
			var order:Dictionary = prizes.request(data.action,data.method)
			if order:
				desk.order("draw",order)
				desk.view("draw",{"state":prizes.view(),"opening":false})
			else:
				desk.notice(prizes.warning)
		"bonus_map":
			reported = []
			download = desk.ask(Load.Kind.BONUS_MAP,{"id":data.id,"token":data.token})
		_:
			return false
	return true

# Hoạt cảnh của các bảng đang mở, chạy trước thao tác của khung.
func advance(delta:float):
	step_prayer(delta)
	if desk.showing("shells") and shells.advance(delta):
		show_shells(false)
	if desk.showing("draw") and prizes.step(delta):
		desk.view("draw",{"state":prizes.view(),"opening":false})

func receive():
	for notice in desk.session.boards:
		match notice[0]:
			50072: receive_shells(notice[1])
			50095: receive_rounds(notice[1])
			50154: receive_prizes(notice[1])
			50135: receive_prayer(notice[1])

func receive_shells(data:Dictionary):
	var opened := desk.showing("shells")
	if data.kind!=0 and not opened:
		return
	shells.receive(data,field.items,opened)
	shell_count = 0
	if desk.session.goods:
		for row in desk.session.goods:
			if row[2]==SHELL_ITEM:
				shell_count += row[9]
	show_shells(data.kind==0 and not opened)

func show_shells(opening:bool):
	var circle:Dictionary = field.visuals.circle
	desk.show("shells",{"opening":opening,"state":{"enabled":shells.enabled,"stage":shells.stage,"pos":shells.pos,
		"storage":shells.storage,"owned":shell_count,"bet":shells.bet,"history":shells.history,
		"turning":shells.left>0,"rates":circle.BetRates,"stages":shells.stages(circle,field.items),
		"revision":shells.stage_version,"reward":shells.reward(circle,field.items)}})

func receive_rounds(data:Dictionary):
	var gear := {}
	for pair in data.get("rows",[data.row] if data.has("row") else []):
		var id := int(pair[0])
		if not gear.has(id):
			var look := desk.gear_look(id)
			if look:
				gear[id] = look
	desk.show("rounds",{"state":data,"gear":gear,"guide":field.visuals.get("round_guide","")})

func receive_prizes(data:Dictionary):
	var opening:bool = data[3][0]==0
	if not opening and not desk.showing("draw"):
		return
	if not prizes.receive(data,field.items,randi_range(3,5)):
		desk.notice("Thông tin vòng quay bị lỗi!")
		return
	if opening:
		var cells := {"slots":{}}
		for card in prizes.rows:
			if card.source:
				card.merge(field.describe_item(card.source,1),true)
				cells.slots[cells.slots.size()] = card
		Bag.decorate(cells,field.items,desk.item_context())
	desk.show("draw",{"state":prizes.view(),"opening":opening})

func receive_prayer(state:Dictionary):
	if state.action!=0 and not desk.showing("prayer"):
		return
	prayer_data = state
	prayer.apply(state,randi_range(20,51))
	if prayer.rolling:
		spin()
	else:
		show_prayer()

func step_prayer(delta:float):
	if not prayer.rolling:
		return
	if not desk.showing("prayer"):
		prayer.rolling = false
		return
	prayer.step(delta)
	if prayer.rolling:
		spin()
	else:
		show_prayer()

func spin():
	desk.view("prayer_spin",{"angle":prayer.angle(),"selected":prayer.selected})

func show_prayer():
	desk.show("prayer",{"state":prayer_data,"angle":prayer.angle(),"selected":prayer.selected,
		"result":prayer.describe(prayer_data,field.visuals.prayers,field.spells.data.skills,field.items,field.icons)})

# Quà tải bản đồ

func bonuses():
	for award in desk.session.bonus_updates:
		if award==null:
			cancel_bonus()
		elif missing<0:
			epoch += 1
			listing = true
			desk.ask(Load.Kind.BONUS_LIST,{"maps":field.tables.maps,"award":award,"epoch":epoch})
		elif missing==0 and not award.get(1,false):
			cancel_bonus()
	if download and [download.percent,download.verifying]!=reported:
		reported = [download.percent,download.verifying]
		desk.view("bonus_progress",{"token":download.request.token,"percent":download.percent,"verifying":download.verifying})

func cancel_bonus():
	epoch += 1
	download = null
	if missing>=0 or listing or desk.showing("bonus"):
		desk.close("bonus")
	missing = -1
	listing = false

func bonus_listed(request:Dictionary,data:Dictionary):
	if request.epoch!=epoch:
		return
	listing = false
	if not data.has("missing"):
		desk.notice("Không thể kiểm tra danh sách bản đồ cần tải.")
		return
	var award:Dictionary = request.award
	if not award.get(1,false) and data.missing.is_empty():
		cancel_bonus()
		return
	missing = data.missing.size()
	var gear := {}
	if award.get(2) is Array:
		for entry in award[2]:
			var look := desk.gear_look(int(entry.get(1,0)))
			if look:
				gear[int(entry.get(1,0))] = look
	desk.show("bonus",{"award":award,"missing":data.missing,"gear":gear})

func bonus_finished(job:Load,data:Dictionary):
	if job!=download:
		return
	download = null
	var outcome:String = data.get("outcome","")
	match outcome:
		"ok": missing -= 1
		"unpack": missing = -1
	desk.view("bonus_result",{"token":job.request.token,"outcome":outcome})
