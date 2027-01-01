extends RefCounted

# Mở bảng hay đổi một ô chọn thì các ô sau được chọn tiếp luôn (KiemTheMobile#465). Thứ tự lấy theo bảng công thức: loại thường của mỗi
# nghề đứng trước, loại "Nhiệm vụ" đứng sau.
var data := {}
var items := {}
# Mã nhiệm vụ -> dòng của bảng nhiệm vụ, để biết nguyên liệu nào do nhiệm vụ phát.
var quests := {}
# Mã các món mà nhiệm vụ đang làm cần chế.
var wanted := []
# Câu nói về món của nhiệm vụ khi nghề chưa đủ cấp. Người chơi chọn gì khác thì bỏ.
var note := ""
# Nguyên liệu của công thức đang chọn -> số đang có.
var held := {}
var sources := {}
var skills := {}
var goods := []
var energy := [0,0]
var gene := 1
var category := -1
var kind := -1
var level := -1
var recipe := {}
var ready := false
var selected := false
var sufficient := false
var displayed_skill := -1
var pending := false
var done := -1                  # công thức vừa chế xong, -1 khi đã chuyển sang món khác
var automatic := false
var full := false               # túi không còn ô trống, server sẽ từ chối
var refused := false            # lần gửi gần nhất bị server từ chối, tới khi chọn món khác hoặc gửi lại
var duration := -1.0
var elapsed := 0.0
var percent := 0

# Trùng craft_feedback.gd của infra.
const REFUSED := -50059
var core := KtmCrafting.new()
var configured := false

# One crafting panel owns one model. Tables are assigned by the host on open.
func bridge() -> RefCounted:
	if not configured and not data.is_empty():
		core.configure(data,items)
		configured = true
	return core

func sync_selection():
	var state:Dictionary = bridge().selection()
	for key in state:
		set(key,state[key])

func reset(tab:int):
	bridge().reset(tab)
	sync_selection()

func choose(group:int,type:int=-1,rank:int=-1):
	bridge().choose(group,type,rank)
	sync_selection()

func rank() -> int:
	return bridge().rank(skills)

func preview(id:int,count:int=1) -> Dictionary:
	return bridge().preview(id,count,items)

func components() -> Dictionary:
	var result:Dictionary = bridge().components()
	for card in result.get("materials",[]):
		card.owned = held.get(int(card.source[2]),0)
	return result

func count():
	held = {}
	if not selected:
		return
	for row in recipe.get("ListStuffRequest",[]):
		held[int(row.ItemTemplateID)] = 0
	for row in goods:
		if held.has(int(row[2])):
			held[int(row[2])] += int(row[9])

# Mọi nguyên liệu của món đang chọn -> số cần có.
func needs() -> Dictionary:
	var result := {}
	for row in recipe.get("ListStuffRequest",[]) if selected else []:
		result[int(row.ItemTemplateID)] = int(row.Number)
	return result

# Nguyên liệu đầu tiên còn thiếu, {} khi đã đủ.
func shortage() -> Dictionary:
	for row in recipe.get("ListStuffRequest",[]) if selected else []:
		if items.has(str(int(row.ItemTemplateID))) and held.get(int(row.ItemTemplateID),0)<int(row.Number):
			return row
	return {}

# Lấy một nguyên liệu ở đâu. Gói nội dung không có bảng hàng của NPC, nhưng mô tả của món bán ở tiệm ghi rõ tiệm nào.
func source(id:int) -> String:
	if not sources.has(id):
		sources[id] = find_source(id)
	return sources[id]

func find_source(id:int) -> String:
	for row in data.get("TotalRecipe",[]):
		if makes(row,id):
			var maker := trade(int(row.Belong))
			return "%s ở nghề %s."%["Gia công" if int(maker.get("Gene",0))==1 else "Chế tạo",maker.get("Name","")]
	for row in quests.values():
		for award in str(row.get("Taskaward","")).split("|",false):
			if award.get_slice(",",0)==str(id):
				return "Nhận từ nhiệm vụ %s, mất thì mua lại ở tiệm Tạp Hóa."%row.Title
	var words:String = items.get(str(id),{}).get("Intro","")
	for clue in [["bán tại tiệm","Mua tại tiệm"],["rơi từ quái","Rơi từ quái"]]:
		var at := words.findn(clue[0])
		if at>=0:
			return clue[1]+words.substr(at+clue[0].length()).get_slice(".",0)+"."
	return "Chạm vào món để xem mô tả."

# Kèm phần đang chọn, và lý do khi không có món nào để hiện. Nghề không có công thức nào thì không đưa ra.
func choices() -> Dictionary:
	var result:Dictionary = bridge().choices(skills)
	var used := {}
	for row in data.get("TotalRecipe",[]):
		used[int(row.Belong)] = true
	for group in result.categories.keys():
		if not used.has(int(group)):
			result.categories.erase(group)
	result.merge({"category":category,"kind":kind,"level":level,"chosen":int(recipe.ID) if selected else -1,"reason":reason()},true)
	return result

func select(id:int):
	refused = false
	bridge().select(id,skills,energy)
	sync_selection()
	count()

func trade_level(group:int) -> int:
	return int(skills.get(group,{}).get(2,-1))

func trade(group:int) -> Dictionary:
	for row in data.get("TotalSkill",[]):
		if int(row.Belong)==group:
			return row
	return {}

func opened(row:Dictionary) -> bool:
	return int(row.SkillLevel)<=trade_level(int(row.Belong))

func rows_of(group:int,type:=-1) -> Array:
	return data.get("TotalRecipe",[]).filter(func(row): return int(row.Belong)==group and (type<0 or int(row.Kind)==type))

# Chọn theo phần đã biết, phần còn thiếu (-1) tự điền: nghề đầu tiên, loại đầu tiên đã mở, bậc cao nhất đã mở, món đầu tiên.
func arrange(group:=-1,type:=-1,step:=-1,id:=-1):
	note = ""
	if group<0:
		for row in data.get("TotalSkill",[]):
			if int(row.Gene)==gene and rows_of(int(row.Belong)):
				group = int(row.Belong)
				break
	var rows := rows_of(group)
	var ready_rows := rows.filter(opened)
	if type<0 and rows:
		type = int((ready_rows if ready_rows else rows)[0].Kind)
	if step<0:
		for row in ready_rows:
			if int(row.Kind)==type:
				step = maxi(step,int(row.SkillLevel))
	choose(group,type,step)
	if id<0:
		var cards:Array = bridge().choices(skills).cards
		id = cards[0].recipe if cards else -1
	if id>=0:
		select(id)

func makes(row:Dictionary,id:int) -> bool:
	return row.ListProduceOut.any(func(product): return int(product.ItemTemplateID)==id)

# Mở đúng món đầu tiên trong wanted có công thức. Nghề chưa đủ cấp thì mở loại của món đó và nói rõ còn thiếu cấp nào.
func seek() -> bool:
	for id in wanted:
		var rows:Array = data.get("TotalRecipe",[]).filter(makes.bind(id))
		if not rows:
			continue
		var usable := rows.filter(opened)
		var row:Dictionary = (usable if usable else rows)[0]
		var group := int(row.Belong)
		reset(int(trade(group).get("Gene",gene)))
		if usable:
			arrange(group,int(row.Kind),int(row.SkillLevel),int(row.ID))
		else:
			arrange(group,int(row.Kind))
			note = "Nhiệm vụ cần %s: nghề %s phải đạt cấp %d, hiện cấp %d."%[items.get(str(id),{}).get("Name","món này"),
				trade(group).get("Name",""),int(row.SkillLevel),maxi(0,trade_level(group))]
		return true
	return false

func reason() -> String:
	if selected:
		return ""
	var rows := rows_of(category,kind)
	if not rows:
		return "Chưa có công thức nào."
	var mine := trade_level(category)
	if mine<0:
		return "Nhân vật chưa có nghề %s."%trade(category).get("Name","này")
	var least := int(rows.map(func(row): return int(row.SkillLevel)).min())
	if least>mine:
		return "Loại này cần nghề cấp %d. Nghề của bạn cấp %d."%[least,mine]
	return "Máy chưa có dữ liệu của món này."

func quantity(id:int) -> int:
	return bridge().quantity(id,goods)

func request() -> Dictionary:
	refused = false
	var result:Dictionary = bridge().request(automatic,goods)
	automatic = result.automatic
	sync_selection()
	return result.order

func begin():
	if recipe:
		percent = 0
		elapsed = 0.0
		duration = bridge().begin()

func advance(delta:float):
	if duration>=0:
		var progress:Array = core.advance(delta)
		elapsed = progress[0]
		duration = progress[1]
		percent = progress[2]

func finish():
	done = int(recipe.ID) if selected else -1
	bridge().finish()
	sync_selection()

# Server không cho chế: dừng luôn, gửi lại cũng bị từ chối như vậy (KiemTheMobile#485).
func refuse():
	bridge().finish()
	sync_selection()
	automatic = false
	refused = true
	done = -1

func details() -> String:
	return bridge().details(goods)

func learn(session:Dictionary):
	energy = session.energy
	goods = session.goods if session.goods is Array else []
	skills = session.trades if session.trades is Dictionary else {}
	count()

func observe(session:Dictionary):
	learn(session)
	for event in session.production:
		if event==50058:
			begin()
		elif event==50059:
			finish()
		elif event==REFUSED:
			refuse()
	# Lõi chỉ tính đủ tinh lực, hoạt lực lúc chọn món. Hồi đủ sau đó thì chọn lại để mở nút.
	if selected and not ready and not pending and points()>=int(recipe.Cost):
		select(int(recipe.ID))

func points() -> int:
	return int(energy[1 if gene==1 else 0])

# Chế được ngay lúc này.
func able() -> bool:
	return selected and ready and not pending and not full and points()>=int(recipe.Cost) and not shortage()

# Món đang xem vừa chế xong: chưa vội nói thiếu nguyên liệu, người mới dễ tưởng là hỏng.
func finished() -> bool:
	return selected and not pending and done==int(recipe.ID)

# Một câu cho người chơi biết còn thiếu gì, hoặc làm gì tiếp.
func hint(unit:String) -> String:
	if note or not selected:
		return note
	if pending:
		return "Đang chế."
	if finished():
		return "Chế xong, món mới đã vào túi."+(" Bấm Chế để làm thêm." if able() else " Túi đã đầy, dọn 1 ô trống để làm tiếp." if full else " Muốn làm thêm thì gom đủ nguyên liệu và %s."%unit)
	if points()<int(recipe.Cost):
		return "Thiếu %s: cần %d, đang có %d."%[unit,int(recipe.Cost),points()]
	var short := shortage()
	if short:
		var id := int(short.ItemTemplateID)
		return "Thiếu %s: có %d/%d. %s"%[items[str(id)].Name.strip_edges(),held[id],int(short.Number),source(id)]
	if full:
		return "Túi đầy, cần 1 ô trống để nhận món."
	if refused:
		return "Chưa chế được, server không nhận yêu cầu này. Xem dòng báo trên màn hình rồi bấm Chế lại."
	if wanted.any(func(id): return makes(recipe,id)):
		return "Nhiệm vụ đang cần món này. Bấm Chế để làm."
	return "Đủ nguyên liệu. Chế để làm một lần, Chế tất cả để làm tới khi hết."

func status() -> Dictionary:
	var result:Dictionary = bridge().status(skills,energy,automatic)
	var unit := "tinh lực" if gene==1 else "hoạt lực"
	result.merge({"unit":unit,"points":points(),"able":able(),"finished":finished(),"refused":refused,"hint":hint(unit),"sufficient":selected and points()>=int(recipe.Cost),
		"summary":"%s %d · Nghề %s cấp %s"%["Tinh lực" if gene==1 else "Hoạt lực",points(),trade(category).get("Name",""),
			str(trade_level(category)) if trade_level(category)>=0 else "N/A"]},true)
	return result
