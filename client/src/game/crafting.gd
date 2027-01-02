extends RefCounted

# Mở bảng hay đổi nghề thì chọn sẵn một món luôn (KiemTheMobile#465). Thứ tự lấy theo bảng công thức: loại thường của mỗi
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
var automatic := false         # đang chế theo đợt: lần này xong thì gửi lần tiếp
# Đợt đang chạy (KiemTheMobile#492): đã xong mấy lần trên bao nhiêu lần. total 0 là không có đợt.
var turn := 0
var total := 0
var stopping := false
var waited := 0.0              # giây từ lúc gửi mà server chưa trả lời
# Món trong bản chỉ xem: nghề chưa đủ cấp nên lõi không cho chọn.
var locked := false
# Các công thức đã rời đi khi chạm vào nguyên liệu, để quay lại.
var trail := []
# Mã món -> số có trong túi, tính cả phần khóa và không khóa.
var stock := {}
var delivery = preload("craft_delivery.gd").new()
var full := false               # túi không còn ô trống, server sẽ từ chối
var silent := false            # refused vì server không trả lời
var refused := false            # lần gửi gần nhất bị server từ chối, tới khi chọn món khác hoặc gửi lại
var duration := -1.0
var elapsed := 0.0
var percent := 0

# Trùng craft_feedback.gd của infra.
const REFUSED := -50059
# Server không trả lời lâu hơn thời gian chế cộng chừng này giây thì thôi chờ, để bảng không bị khóa mãi.
const PATIENCE := 12.0
const ELEMENTS := ["Hệ Kim","Hệ Mộc","Hệ Thủy","Hệ Hỏa","Hệ Thổ"]
var core := KtmCrafting.new()
var configured := false
# Mục lục của bảng công thức, dựng một lần khi mở bảng.
var by_id := {}
var by_trade := {}
var by_product := {}
var names := {}

# One crafting panel owns one model. Tables are assigned by the host on open.
func bridge() -> RefCounted:
	if not configured and not data.is_empty():
		core.configure(data,items)
		configured = true
		for row in data.get("TotalRecipe",[]):
			if not row.ListProduceOut:
				continue
			by_id[int(row.ID)] = row
			by_trade.get_or_add(int(row.Belong),[]).append(row)
			for product in row.ListProduceOut:
				by_product.get_or_add(int(product.ItemTemplateID),[]).append(row)
		for row in data.get("TotalRecipeDesc",[]):
			names[int(row.KindId)] = row.Name
	return core

func sync_selection():
	var kept := recipe
	var state:Dictionary = bridge().selection()
	for key in state:
		set(key,state[key])
	if locked:                                                 # lõi vẫn nhớ món chọn trước đó
		recipe = kept

func reset(tab:int):
	locked = false
	bridge().reset(tab)
	sync_selection()

func choose(group:int,type:int=-1,rank:int=-1):
	locked = false
	bridge().choose(group,type,rank)
	sync_selection()

func preview(id:int,count:int=1) -> Dictionary:
	return bridge().preview(id,count,items)

func components() -> Dictionary:
	var result := {"products":[],"materials":[]}
	if not selected and not locked:
		return result
	for row in recipe.ListProduceOut:
		var card := preview(int(row.ItemTemplateID))
		if card:
			card.rate = int(row.Rate)
			result.products.append(card)
	for row in recipe.ListStuffRequest:
		var id := int(row.ItemTemplateID)
		var card := preview(id,int(row.Number))
		if card:
			card.merge({"owned":held.get(id,0),"need":int(row.Number),"where":source(id),"recipe":int(maker(id).get("ID",-1))},true)
			result.materials.append(card)
	return result

func count():
	held = {}
	stock = {}
	for row in goods:
		stock[int(row[2])] = stock.get(int(row[2]),0)+int(row[9])
	if selected or locked:
		for row in recipe.get("ListStuffRequest",[]):
			held[int(row.ItemTemplateID)] = stock.get(int(row.ItemTemplateID),0)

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

# Công thức làm ra một món, ưu tiên công thức nghề đã đủ cấp. {} khi không có.
func maker(id:int) -> Dictionary:
	var first := {}
	for row in by_product.get(id,[]):
		if opened(row):
			return row
		if not first:
			first = row
	return first

# Số lần làm được một công thức lúc này, chưa tính túi đầy.
func times(row:Dictionary) -> int:
	if not opened(row):
		return 0
	var most := 9999
	if int(row.Cost)>0:
		most = points()/int(row.Cost)
	for need in row.ListStuffRequest:
		if not items.has(str(int(need.ItemTemplateID))):        # như shortage(): món máy chưa có dữ liệu thì bỏ qua
			continue
		most = mini(most,stock.get(int(need.ItemTemplateID),0)/maxi(1,int(need.Number)))
	return most

# Mã các công thức của nghề đang mở làm được ngay.
func enough() -> Array:
	return rows_of(category).filter(func(row): return times(row)>0).map(func(row): return int(row.ID))

# Lấy một nguyên liệu ở đâu. Gói nội dung không có bảng hàng của NPC, nhưng mô tả của món bán ở tiệm ghi rõ tiệm nào.
func source(id:int) -> String:
	if not sources.has(id):
		sources[id] = find_source(id)
	return sources[id]

func find_source(id:int) -> String:
	var row := maker(id)
	if row:
		var owner := trade(int(row.Belong))
		return "%s ở nghề %s."%["Gia công" if int(owner.get("Gene",0))==1 else "Chế tạo",owner.get("Name","")]
	for quest in quests.values():
		for award in str(quest.get("Taskaward","")).split("|",false):
			if award.get_slice(",",0)==str(id):
				return "Nhận từ nhiệm vụ %s, mất thì mua lại ở tiệm Tạp Hóa."%quest.Title
	var words:String = items.get(str(id),{}).get("Intro","")
	for clue in [["bán tại tiệm","Mua tại tiệm"],["rơi từ quái","Rơi từ quái"]]:
		var at := words.findn(clue[0])
		if at>=0:
			return clue[1]+words.substr(at+clue[0].length()).get_slice(".",0)+"."
	return "Chạm vào món để xem mô tả."

# Cả nghề đang mở: các nghề cùng nhóm, loại món, mọi công thức. Nghề không có công thức nào thì không đưa ra.
func choices() -> Dictionary:
	var trades := []
	for row in data.get("TotalSkill",[]):
		if int(row.Gene)==gene and rows_of(int(row.Belong)):
			trades.append({"id":int(row.Belong),"name":row.Name,"level":trade_level(int(row.Belong))})
	var kinds := {}
	for row in rows_of(category):
		kinds[int(row.Kind)] = names.get(int(row.Kind),"")
	var back := ""
	if trail:
		back = items.get(str(int(by_id[trail[-1]].ListProduceOut[0].ItemTemplateID)),{}).get("Name","").strip_edges()
	return {"gene":gene,"trades":trades,"trade":category,"kinds":kinds,"chosen":int(recipe.ID) if selected or locked else -1,"back":back,"reason":reason()}

# Dòng của một công thức trong danh sách. Bảng nghề lớn nhất có 729 dòng nên chỉ dựng phần danh sách cần.
func listing(row:Dictionary) -> Dictionary:
	var card := preview(int(row.ListProduceOut[0].ItemTemplateID))
	if card:
		card.merge({"recipe":int(row.ID),"id":int(row.ID),"kind":int(row.Kind),"level":int(row.SkillLevel),
			"series":ELEMENTS.find(card.element)+1,"locked":not opened(row)},true)
	return card

func select(id:int):
	refused = false
	bridge().select(id,skills,energy)
	sync_selection()
	count()

# Chọn một công thức bất kỳ của nhóm nghề nào cũng được. Nghề chưa đủ cấp thì chỉ xem.
func inspect(id:int):
	var row:Dictionary = by_id.get(id,{})
	if not row:
		return
	note = ""
	done = -1
	var tab := int(trade(int(row.Belong)).get("Gene",gene))
	if tab!=gene:
		reset(tab)
	choose(int(row.Belong),int(row.Kind),int(row.SkillLevel))
	select(id)
	if not selected:
		locked = true
		recipe = row
		count()

# Sang công thức làm ra một nguyên liệu, nhớ món đang xem để quay lại.
func follow(id:int) -> bool:
	var row := maker(id)
	if not row or not recipe:
		return false
	trail.append(int(recipe.ID))
	inspect(int(row.ID))
	return true

func back():
	if trail:
		inspect(trail.pop_back())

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
	bridge()
	var rows:Array = by_trade.get(group,[])
	return rows if type<0 else rows.filter(func(row): return int(row.Kind)==type)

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
		for row in rows:
			if int(row.Kind)==type and int(row.SkillLevel)==step:
				id = int(row.ID)
				break
	if id>=0:
		select(id)
	elif rows:
		# Cả loại này chưa mở: xem món cần cấp thấp nhất.
		var nearest := {}
		for row in rows:
			if int(row.Kind)==type and (not nearest or int(row.SkillLevel)<int(nearest.SkillLevel)):
				nearest = row
		inspect(int(nearest.ID))

func makes(row:Dictionary,id:int) -> bool:
	return row.ListProduceOut.any(func(product): return int(product.ItemTemplateID)==id)

# Mở đúng món đầu tiên trong wanted có công thức. Nghề chưa đủ cấp thì mở loại của món đó và nói rõ còn thiếu cấp nào.
func seek() -> bool:
	for id in wanted:
		bridge()
		var rows:Array = by_product.get(id,[])
		if not rows:
			continue
		var usable := rows.filter(opened)
		var row:Dictionary = (usable if usable else rows)[0]
		var group := int(row.Belong)
		reset(int(trade(group).get("Gene",gene)))
		if usable:
			arrange(group,int(row.Kind),int(row.SkillLevel),int(row.ID))
		else:
			inspect(int(row.ID))
			note = "Nhiệm vụ cần %s: nghề %s phải đạt cấp %d, hiện cấp %d."%[items.get(str(id),{}).get("Name","món này"),
				trade(group).get("Name",""),int(row.SkillLevel),maxi(0,trade_level(group))]
		return true
	return false

# Vì sao bảng không có món nào.
func reason() -> String:
	if selected or locked:
		return ""
	var rows := rows_of(category,kind)
	if not rows:
		return "Chưa có công thức nào."
	return "Máy chưa có dữ liệu của món này."

# Bắt đầu một đợt: chế từng này lần, 0 là tới khi hết nguyên liệu hoặc điểm.
func start(wish:int):
	var most := times(recipe) if selected else 0
	total = maxi(1,mini(wish,most) if wish>0 else most)
	turn = 0
	stopping = false
	refused = false
	automatic = true

# Lần đang chế vẫn chạy nốt, server đã trừ nguyên liệu lúc bắt đầu.
func stop():
	automatic = false
	stopping = pending
	if not pending:
		total = 0

func request() -> Dictionary:
	refused = false
	if locked:
		automatic = false
		return {}
	var result:Dictionary = bridge().request(automatic,goods)
	automatic = result.automatic
	sync_selection()
	if result.order.has("id"):
		waited = 0.0
		delivery.expect(recipe,stock)
	return result.order

func begin():
	if recipe:
		percent = 0
		elapsed = 0.0
		duration = bridge().begin()

func advance(delta:float):
	delivery.advance(delta)
	if pending:
		waited += delta
		if waited>PATIENCE+float(recipe.get("MakeTime",0))/18.0:
			refuse()
			silent = true
	if duration>=0:
		var progress:Array = core.advance(delta)
		elapsed = progress[0]
		duration = progress[1]
		percent = progress[2]

func finish():
	done = int(recipe.ID) if selected else -1
	turn += 1
	delivery.close(turn)
	bridge().finish()
	sync_selection()
	if turn>=total or not automatic:
		automatic = false
		stopping = false
		total = 0

# Server không cho chế: dừng luôn, gửi lại cũng bị từ chối như vậy (KiemTheMobile#485).
func refuse():
	bridge().finish()
	sync_selection()
	delivery.cancel()
	automatic = false
	stopping = false
	total = 0
	refused = true
	silent = false
	done = -1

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
	delivery.watch(stock)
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
	return selected and not pending and not automatic and done==int(recipe.ID)

# Mọi thứ đang cản việc chế, mỗi thứ một câu. Nói đủ một lần để khỏi gom xong thứ này mới biết còn thiếu thứ kia.
func warnings(unit:String) -> Array:
	var result := []
	if locked:
		return ["Cần nghề %s cấp %d, hiện cấp %d."%[trade(category).get("Name",""),int(recipe.SkillLevel),maxi(0,trade_level(category))]]
	if not selected:
		return result
	if points()<int(recipe.Cost):
		result.append("Thiếu %s: cần %d, đang có %d."%[unit,int(recipe.Cost),points()])
	for row in recipe.ListStuffRequest:
		var id := int(row.ItemTemplateID)
		if items.has(str(id)) and held.get(id,0)<int(row.Number):
			result.append("Thiếu %s: có %d/%d. %s"%[items[str(id)].Name.strip_edges(),held.get(id,0),int(row.Number),source(id)])
	if full:
		result.append("Túi đầy, cần 1 ô trống để nhận món.")
	return result

# Một câu cho người chơi biết đang ở đâu, hoặc làm gì tiếp. Thứ còn thiếu nằm ở warnings().
func hint(blocked:Array) -> String:
	if note:
		return note
	if pending:
		return "Làm nốt lần này rồi dừng." if stopping else ""
	if refused:
		return "Server chưa trả lời. Kiểm tra mạng rồi bấm lại." if silent else "Chưa chế được, server không nhận yêu cầu này. Xem dòng báo trên màn hình rồi bấm lại."
	if finished():
		return "Chế xong, món mới đã vào túi."
	if blocked:
		return blocked[0]
	if selected and wanted.any(func(id): return makes(recipe,id)):
		return "Nhiệm vụ đang cần món này."
	return ""

func status() -> Dictionary:
	var result:Dictionary = bridge().status(skills,energy,automatic)
	var unit := "tinh lực" if gene==1 else "hoạt lực"
	var blocked := warnings(unit)
	if locked:
		result.merge({"cost":int(recipe.Cost),"gain":int(recipe.ExpGain)},true)
	result.merge({"unit":unit,"points":points(),"energy":[int(energy[0]),int(energy[1])],"able":able(),"finished":finished(),"refused":refused,
		"hint":hint(blocked),"warnings":blocked,"locked":locked,"sufficient":selected and points()>=int(recipe.Cost),
		"most":times(recipe) if selected and not full else 0,"made":turn,"total":total,"stopping":stopping,
		"refill":"Hồi bằng %s, Vỏ Sò Vàng hoặc nhiệm vụ Bao Vạn Đồng."%("Tinh Khí Tán" if gene==1 else "Hoạt Khí Tán"),
		"trade":trade(category).get("Name",""),"level":trade_level(category),"exp":maxi(0,int(result.experience)),"goal":int(result.threshold)},true)
	return result
