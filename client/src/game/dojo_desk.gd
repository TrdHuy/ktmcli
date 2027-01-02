# Chuỗi tân thủ "Thiên Võ Đường" (KiemTheMobile#517): bảng chọn phái, dòng nhiệm vụ, nghi lễ bái sư. Server giữ kịch bản, ở đây chỉ đọc
# Hero.dojo và gửi lại thao tác của người chơi.
extends RefCounted

const Desk = preload("desk.gd")
const Data = preload("../../libs/gamedata/src/module.gd")
const Equipment = preload("equipment.gd")
const Presentation = preload("presentation.gd")
const Quickbar = preload("quickbar.gd")
const Next = Data.Dojo.Next
const ROW := -517                                            # mã của dòng chuỗi tân thủ trong bảng nhiệm vụ
const FIRST := 2                                             # Thiên Vương được chọn sẵn ở lần đầu
const PATIENCE := 8.0                                        # giây chờ server trả lời, quá thì mở khóa nút
const GATHER := 0.4                                          # giây chờ nốt các món vừa nhận rồi mới vào nghi lễ
# Một vòng múa chiêu, mỗi giây RATE khung: ra chiêu, hiệu ứng, rồi đứng nghỉ tới hết vòng.
const RATE := 20
const CAST := 14
const GLOW := 20
const ROUND := 36

var desk:Desk
var field
var travel
var seen:Data.Dojo = null       # gói đã xử lý gần nhất
var mode := ""
var view := {"faction":0,"route":0,"skill":0}
var refusal := ""
var asked := ""                 # yêu cầu đang chờ trả lời
var waited := 0.0
var refreshed := false          # đã hỏi lại vì chưa có danh sách phái
var showing := ""               # chiêu đang chờ hình để múa, rỗng là đã gửi đủ
enum Shown {NONE, SPARE, STAND}
var standing := Shown.NONE      # dáng đã gửi trong lúc chờ đủ hình: dáng đang mặc ngoài bản đồ, rồi dáng đứng cầm vũ khí của nhánh
var rite := -1.0                # giây còn lại tới nghi lễ, âm là không có
var items := []
var rows := []                  # bảng nhiệm vụ đã thay dòng chính, giữ nguyên khi không có gì đổi
var rows_from := []

func _init(shared:Desk,roads):
	desk = shared
	field = shared.field
	travel = roads

func handle(op:String,data:Dictionary) -> bool:
	if op=="quest_detail" and data.get("mini",false) and data.db==ROW:
		if active():
			follow()
		return true
	match op:
		"dojo":
			if active():
				act(data)
		_: return false
	return true

# Còn trong chuỗi và nhân vật do mình điều khiển.
func active() -> bool:
	return not desk.watching and desk.playing() and seen!=null and seen.stage>0

func act(data:Dictionary):
	match data.action:
		"open":
			open("change" if seen.faction else "first")
		"close":
			if mode!="first":
				desk.close("dojo")
		"look":
			if not asked:
				look(data.faction,data.route,data.skill)
				refusal = ""
				refresh()
		"go":
			send("go",0,0)
		"choose":
			if mode!="join" and not asked and choosable(data.faction,data.route):
				if data.faction==seen.faction and data.route==seen.route:
					desk.close("dojo")
				else:
					send("choose",data.faction,data.route)
		"join":
			if mode=="join" and not asked and choosable(data.faction,data.route):
				items = []
				send("join",data.faction,data.route)

# Bấm dòng nhiệm vụ.
func follow():
	match seen.next:
		Next.CHOOSE:
			open("change" if seen.faction else "first")
		Next.JOIN:
			open("join")
		Next.GO:
			send("go",0,0)
		_:
			if seen.map:
				var route:Dictionary = field.navigate_link(seen.map,Vector2(seen.x,seen.y))
				desk.quest_feedback(route)
				travel.follow(route)

func send(action:String,faction:int,route:int):
	if asked:
		return
	asked = action
	waited = 0.0
	refusal = ""
	desk.order("dojo",{"action":action,"faction":faction,"route":route})
	if desk.showing("dojo"):
		refresh()

# Gọi mỗi khung. ready: cảnh đã mở và không có bảng hồi sinh.
func advance(delta:float,ready:bool):
	var next:Data.Dojo = desk.session.get("dojo")
	if not is_same(next,seen):
		receive(next)
	if asked or rite>=0:
		collect()
	if asked:
		waited += delta
		if waited>=PATIENCE or desk.watching or not desk.playing():
			asked = ""
			if desk.showing("dojo") and active():
				refresh()
	if desk.watching:
		rite = -1.0
		return
	if rite>=0 and ready:
		rite = maxf(0,rite-delta)
		if rite==0:
			rite = -1.0
			desk.view("dojo_joined",{"faction":view.faction,"route":view.route,"items":items})
	if ready and active() and seen.next==Next.CHOOSE and not seen.faction and not desk.showing("dojo"):
		open("first")
	if showing and desk.showing("dojo"):
		perform()

func receive(next:Data.Dojo):
	var before := seen
	seen = next
	if next==null or next.stage==0:
		asked = ""
		if desk.showing("dojo"):
			desk.close("dojo")
		if next!=null and before!=null and before.stage>0:
			view = {"faction":next.faction if next.faction else int(desk.session.faction),"route":next.route if next.route else int(desk.session.route),"skill":0}
			rite = GATHER
		return
	# Gói đếm quái có thể tới trước câu trả lời, nên đổi phái và bái sư chỉ xong khi trạng thái đã đổi theo hoặc bị từ chối.
	var chosen:bool = asked=="choose" and next.faction==view.faction and next.route==view.route
	if next.refusal or chosen or asked in ["go","refresh"]:
		asked = ""
	if next.refusal:
		refusal = next.refusal
	if desk.watching:
		return
	if desk.showing("dojo"):
		if chosen and not next.refusal:
			desk.close("dojo")
		else:
			refresh()
	else:
		desk.notice(next.refusal)

func collect():
	for event in desk.session.item_hints:
		if field.items.has(str(event.item)) and suits(field.items[str(event.item)]):
			items.append(field.describe_item(event.row,event.amount).merged({"name":field.items[str(event.item)].Name},true))

# Môn phái phát binh khí của cả hai nhánh. Nghi lễ chỉ nhắc món của nhánh vừa chọn.
func suits(item:Dictionary) -> bool:
	if not item.get("IsEquip",false) or Equipment.slot(int(item.DetailType))!=3:
		return true
	return int(item.Category)==int(field.items.get(str(weapon()),{}).get("Category",-1))

func open(next:String):
	if not seen.kits:
		if not refreshed:
			refreshed = true
			send("refresh",0,0)
		return
	mode = next
	refusal = ""
	look(seen.faction if seen.faction else FIRST,seen.route,0)
	refresh(true)

func schools() -> Dictionary:
	return field.visuals.get("factions",{})

# Lý do không chọn được phái này, rỗng là chọn được.
func barred(faction:int) -> String:
	var gender := int(schools().get(str(faction),{}).get("Gender",-1))
	return "" if gender==-1 or gender==int(field.female) else ["Chỉ nhận nam","Chỉ nhận nữ"][gender]

func kit(faction:int,route:int) -> Array:
	for row in seen.kits:
		if row[0]==faction and row[1]==route:
			return row
	return []

func choosable(faction:int,route:int) -> bool:
	return not kit(faction,route).is_empty() and not barred(faction)

# Phần đang xem. Thiếu nhánh hoặc chiêu thì lấy cái đầu, phái không chọn được thì lấy phái chọn được đầu tiên.
func look(faction:int,route:int,skill:int):
	var open_kits := seen.kits.filter(func(row): return not barred(row[0]))
	var same := open_kits.filter(func(row): return row[0]==faction)
	var found:Array = kit(faction,route) if same else []
	if not found:
		if not same and not open_kits:
			return
		found = same[0] if same else open_kits[0]
	var next := {"faction":found[0],"route":found[1],"skill":skill if skill in found[2] else (found[2][0] if found[2] else 0)}
	if next!=view or not showing:
		view = next
		showing = "%d/%d"%[view.route,view.skill]
		standing = Shown.NONE

func refresh(opening:=false):
	var state := {"mode":mode,"factions":factions(),"busy":asked!="","refusal":refusal}.merged(view)
	if opening:
		desk.show("dojo",{"state":state})
	else:
		desk.view("dojo",{"state":state})

func factions() -> Array:
	var result := []
	for row in seen.kits:
		var school:Dictionary = schools().get(str(int(row[0])),{})
		if not school:
			continue
		if not result or result[-1].id!=row[0]:
			result.append({"id":row[0],"name":school.Name,"element":int(school.Elemental),"locked":barred(row[0]),"routes":[]})
		var branch := branches(school).filter(func(sub): return int(sub.ID)==row[1])
		result[-1].routes.append({"id":row[1],"name":branch[0].Name if branch else "","skills":row[2].map(describe)})
	return result

static func branches(school:Dictionary) -> Array:
	return school.Subs.values() if school.Subs is Dictionary else school.Subs

func describe(id:int) -> Dictionary:
	var skill:Dictionary = field.spells.skill(id)
	return {"id":id,"name":skill.get("Name",""),"text":skill.get("FullDesc",""),"icon":field.effect_tables.icons.get(skill.get("Icon",""),[]),
		"attack":skill.is_empty() or Quickbar.strikes(skill)}

# Nhân vật múa chiêu đang xem: cầm vũ khí của nhánh, mặc áo của mình. Hình nào có trước thì hiện trước, đủ hình ra chiêu thì gửi lại.
func perform():
	var skill:Dictionary = field.spells.skill(view.skill)
	var skin := outfit()
	if not skin:
		return
	var male:bool = not field.female
	var stand:String = field.wardrobe.select(skin,male,0,"NormalStand")
	if stand and standing!=Shown.STAND:
		standing = Shown.STAND
		perform_with(field.wardrobe.cache[stand],[],null)
	elif not stand and standing==Shown.NONE:
		var spare := worn(male)
		if spare:
			standing = Shown.SPARE
			perform_with(spare,[],null)
	var action := "NormalAttack" if int(skill.get("CastActionID",0)) in [5,9] else "Magic"
	var cast:String = field.wardrobe.select(skin,male,0,action)
	var burst = effect(skill)
	if not stand or burst==null or not cast and not field.wardrobe.unavailable(skin,male,0,action):
		return
	showing = ""
	perform_with(field.wardrobe.cache[stand],field.wardrobe.cache[cast] if cast else [],burst)

# Dáng đứng đang có sẵn của bộ đồ đang mặc, rỗng khi chưa nạp dáng nào.
func worn(male:bool) -> Array:
	for action in ["NormalStand","FightStand"]:
		for direction in 8:
			var key:String = field.wardrobe.pose_key(field.suit,male,direction,action)
			if field.wardrobe.cache.has(key):
				return field.wardrobe.cache[key]
	return []

# burst null là hình của chiêu còn đang tải: gửi effect rỗng để bảng báo đang tải.
func perform_with(stand:Array,cast:Array,burst):
	var poses := []
	var glow := []
	for i in ROUND:
		if cast and i<CAST:
			poses.append(cast[i*cast.size()/CAST])
		else:
			poses.append(stand[(i*stand.size()*2/RATE)%stand.size()])
		glow.append(burst[i*burst.size()/GLOW] if burst and i<GLOW else [])
	desk.view("dojo_show",{"skill":view.skill,"model":desk.session.role,"poses":poses,"glow":{},"effect":glow if burst!=null else []})

# Khung hiệu ứng [hình, ô] của chiêu: quầng lúc ra chiêu, không có thì trạng thái nó để lại, rồi tới chỗ trúng. null khi hình đang tải.
func effect(skill:Dictionary):
	for choice in [[skill.get("CastEffectID",0),"Aura"],[skill.get("StateEffectID",0),"Aura"],[skill.get("ID",0),"Explode"]]:
		if int(choice[0])<=0:
			continue
		var key:String = field.magic.request(int(choice[0]),choice[1],0)
		if field.magic.pending.has(key):
			return null
		var clip:Dictionary = field.magic.clips.get(key,{})
		if clip.get("frames"):
			return clip.frames.map(func(box): return [clip.image,box])
	return []

func outfit() -> Dictionary:
	if not field.suit:
		return {}
	var skin:Dictionary = field.suit.duplicate()
	skin.Rider = ""
	skin.erase("IsRiding")
	skin.Weapon = Presentation.wardrobe(field.visuals.parts,field.items,not field.female,[-1,weapon()],false).Weapon
	return skin

# Vũ khí của nhánh là loại mà chiêu đầu tiên có đòi vũ khí đang đòi. Lấy món đầu bảng của loại đó.
var weapons := {}

func weapon() -> int:
	var category := 0
	for id in kit(view.faction,view.route)[2]:
		category = int(field.spells.skill(id).get("WeaponLimit",0))
		if category:
			break
	if not weapons.has(category):
		weapons[category] = -1
		for code in field.items:
			var item:Dictionary = field.items[code]
			if category and item.get("IsEquip",false) and int(item.get("Category",0))==category and Equipment.slot(int(item.DetailType))==3:
				weapons[category] = int(code)
				break
	return weapons[category]

# Bảng nhiệm vụ: chặng đang làm thay cho nhiệm vụ chính.
func tasks(tracked:Array) -> Array:
	if seen==null or seen.stage==0:
		rows_from = []
		return tracked
	if rows_from and is_same(rows_from[0],tracked) and is_same(rows_from[1],seen):
		return rows
	rows_from = [tracked,seen]
	var moves:bool = seen.next!=Next.NONE or seen.map>0
	var row := {"id":ROW,"db":ROW,"title":"[Tân thủ] "+seen.title,"detail":seen.goal,"progress":"%d/%d"%[seen.done,seen.total] if seen.total else "",
		"done":seen.total>0 and seen.done>=seen.total,"goal":{"type":"dojo"} if moves else {},"main":true}
	rows = [row]+tracked.filter(func(task): return int(field.tasks.definitions.get(str(int(task.id)),{}).get("TaskClass",-1))!=0)
	return rows
