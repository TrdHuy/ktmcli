extends RefCounted
# Tên trong Targets.NAMES (KiemTheMobile#437) -> chỗ trên màn hình lúc này. Đổi chỗ hay đổi tên một nút của HUD hoặc bảng thì sửa ở đây.
# Món nhiệm vụ, món mặc được, dòng nhiệm vụ do game đánh dấu sẵn trong data của bảng ("goal", "wearable", "quest", "main").

const Canvas = preload("canvas.gd")
const LEAST := 0.5                                           # còn thấy ít nhất chừng này diện tích thì mới chỉ vào
var view
var layer:Control                                            # khung lời dẫn, không tính là che
var asked := ""
var searched := []
var answer := -1

func _init(shared,own:Control):
	view = shared
	layer = own

# {"rect": theo điểm của màn, "round": nút tròn, "choice": vùng có nhiều nút để tự chọn}. Rỗng khi ẩn, bị khóa, ngoài màn hoặc bị bảng khác che.
# checked: dò cả việc bị che, tốn nhất nên không gọi mỗi khung.
func spot(name:String,checked:=true) -> Dictionary:
	var found := seek(name)
	if not found or not found[0] is CanvasItem or not found[0].is_visible_in_tree():
		return {}
	var node:CanvasItem = found[0]
	if node is BaseButton and node.disabled:
		return {}
	var whole:Rect2 = found[1] if found.size()>1 else node.get_global_rect()
	var seen := whole.intersection(view.layers.get_global_rect())
	if not whole.has_area() or seen.get_area()<whole.get_area()*LEAST or checked and covered(node,seen.get_center()):
		return {}
	return {"rect":seen,"round":found.size()>2,"choice":node in [view.dialogue.scroll,view.skill_tree.tabs,view.crafting.panel,view.dojo.list,view.dojo.skills]}

func covered(node:Node,point:Vector2) -> bool:
	var top := Canvas.topmost(view.layers,point)
	return top!=null and top!=node and not node.is_ancestor_of(top) and not top.is_ancestor_of(node) and not layer.is_ancestor_of(top)

# Nút nằm trong một vùng cuộn: chỉ phần đang nhìn thấy, cuộn khuất quá nửa thì coi như không có.
func inside(node:Control,scroll:Control) -> Array:
	var whole := node.get_global_rect()
	var seen := whole.intersection(scroll.get_global_rect())
	return [node,seen] if whole.has_area() and seen.get_area()>=whole.get_area()*LEAST else []

# [node], [node, vùng] hoặc [node, vùng, true] khi là nút tròn. Rỗng khi lúc này không có chỗ đó.
func seek(name:String) -> Array:
	match name:
		"hud.stick":
			var stick:Dictionary = view.hud.state.get("stick",{})
			return disc(stick.center,stick.diameter/2) if stick else []
		"hud.attack": return cell(0)
		"hud.skill":
			var keys:Array = view.hud.skill_bar.keys
			for i in range(1,keys.size()):
				if keys[i]:
					return cell(i)
			return []
		"hud.auto": return cell(-2)                             # cột phải từ dưới lên: chọn mục tiêu, Auto Train, Auto PK
		"hud.mount": return [view.mount]
		"hud.jump": return [view.bottom.jump]
		"hud.portrait": return [view.profile.portrait_hit]
		"hud.map": return [view.radar,view.radar.plaque()] if view.radar.folded else [view.radar]
		"hud.quick_item": return [view.quick_items.bar]
		"hud.menu": return [view.bottom.toggle]
		"hud.bag": return [view.bottom.bag]
		"hud.profile": return [view.profile.launch]
		"hud.skills": return [view.skill_tree.launch]
		"hud.settings": return [view.settings.launch]
		"hud.talk": return [view.npc_talk]
		"hud.crafting": return [view.crafting.launch]
		"hud.dojo": return [view.dojo_hud.change]
		"dojo.factions": return [view.dojo.list]
		"dojo.skills": return [view.dojo.skills]
		"dojo.accept": return [view.dojo.accept]
		"quest.main": return quest()
		"quest.tab": return [] if view.team.mini.quests.button_pressed else [view.team.mini.quests]
		"quest.unfold": return [view.team.mini.expand]
		"dialogue.quest":
			var line:Button = view.dialogue.answers.get(view.dialogue.current.get("quest"))
			return inside(line,view.dialogue.scroll) if line else []
		"dialogue.answers": return answers()
		"dialogue.close": return [view.dialogue.close]
		"shop.goal":
			if view.shop.section==1:                               # đang ở tab Bán: về tab Mua trước
				return [view.shop.tabs[0]] if view.shop.offers.any(func(offer): return offer.get("goal",0)>0) else []
			for card in view.shop.rows.cards:
				if card.row.get("goal",0)>0:
					var found := inside(card.node,view.shop.rows)
					if found:                                       # nửa dưới của thẻ là mua, hình ở nửa trên chỉ mở mô tả
						var whole:Rect2 = card.node.get_global_rect()
						found[1] = found[1].intersection(Rect2(whole.position+whole.size*Vector2(0,0.5),whole.size*Vector2(1,0.5)))
					return found
			return []
		"shop.more": return [view.shop.more] if view.shop.lacking() else []
		"shop.buy": return [view.shop.buy]
		"bag.goal","bag.wearable":
			for box in view.bag.grid.get_children():
				if box.entry.get(name.get_slice(".",1),false):
					return inside(box,view.bag.scroll)
			return []
		"item.use","item.wear": return [view.item_details.action("use" if name=="item.use" else "equip")]
		"profile.points":
			var allocation:Control = view.profile.allocation
			if not allocation.visible:
				return [view.profile.points]
			for row in allocation.rows:
				if not row[2].disabled:
					return [row[2]]
			return []
		"profile.confirm": return [view.profile.allocation.accept]
		"skills.points":
			for row in view.skill_tree.cells:
				if row.more.visible and not row.more.disabled:
					return inside(row.more,view.skill_tree.list)
			# Thẻ đầu là kỹ năng chung, không cộng được: chỉ các thẻ nhánh võ công bên cạnh.
			var tabs:Array = view.skill_tree.tabs.get_children()
			if view.skill_tree.selected==0 and tabs.size()>1:
				return [view.skill_tree.tabs,tabs[1].get_global_rect().merge(tabs[-1].get_global_rect())]
			return []
		"skills.confirm": return [view.skill_tree.apply]
		"crafting.make": return [view.crafting.once]
		"crafting.filters":
			var open:Array = [view.crafting.kinds,view.crafting.levels]+([view.crafting.series] if view.crafting.series.visible else [])
			var area:Rect2 = view.crafting.search.get_global_rect()
			for menu in open:
				area = area.merge(menu.get_global_rect())
			return [view.crafting.panel,area]
		"crafting.parts": return [view.crafting.column]
		"crafting.refine": return [view.crafting.modes[0]]
		"crafting.forge": return [view.crafting.modes[1]]
		"crafting.trades": return [view.crafting.trade_row]
		"crafting.list": return [view.crafting.list]
		"crafting.goal":
			for line in view.crafting.list.lines:
				if line.node.visible and line.row.id==view.crafting.choices.chosen:
					return inside(line.node,view.crafting.list)
			return []
		"crafting.stage": return [view.crafting.middle]
		"crafting.amount": return [view.crafting.panel,view.crafting.less.get_global_rect().merge(view.crafting.most.get_global_rect())]
		"crafting.close": return [view.crafting.close]
		# Không nằm trong Targets: guide_layer tự chỉ khi bảng nó dẫn vào đã xong việc.
		"item.close": return [view.item_details.close]
		"bag.close": return [view.bag.close]
		"shop.close": return [view.shop.close]
		"skills.close": return [view.skill_tree.close]
		"profile.close": return [view.profile.allocation.close if view.profile.allocation.visible else view.profile.leave]
	return []

func disc(center:Vector2,radius:float) -> Array:
	return [view.hud,Rect2(center-Vector2.ONE*radius,Vector2.ONE*radius*2),true]

# Nút vẽ thẳng trên HUD, xem skill_bar.gd.
func cell(index:int) -> Array:
	var cells:Array = view.hud.skill_bar.cells
	if not cells or view.bottom.controls or not view.hud.skill_bar.visible:
		return []
	var place:Array = cells[index]
	return [view.hud,place[2]] if place.size()>2 else disc(place[0],place[1])

func quest() -> Array:
	var mini = view.team.mini
	if not mini.tasks.is_visible_in_tree():
		return []
	for node in mini.task_nodes.values():
		if node.item.get("main",false):
			return inside(node.card,mini.tasks)
	return []

# Nút mà lời dẫn gọi đúng tên trong một vùng nhiều nút: câu trả lời, nghề, công thức. null khi không nhắc nút nào hoặc nó đang khuất.
func named(name:String,text:String) -> Button:
	match name:
		"dialogue.answers":
			var lines:Array = view.dialogue.answers.values()
			return pick(lines,lines.map(func(line): return line.get_child(-1).get_parsed_text()),text)
		"crafting.trades":
			var tabs:Array = view.crafting.trades.filter(func(tab): return tab.visible)
			return pick(tabs,tabs.map(func(tab): return tab.text),text)
		"crafting.list":
			var id := recipe(text)
			return view.crafting.list.node_of(id) if id>=0 else null
	return null

# Tên dài nhất có trong lời dẫn.
func pick(things:Array,names:Array,text:String):
	var found = null
	var longest := 2                                             # chữ quá ngắn thì dễ trùng ngẫu nhiên
	for i in things.size():
		var label:String = names[i].strip_edges()
		if label.length()>longest and label in text:
			longest = label.length()
			found = things[i]
	return found

# Công thức được gọi tên, -1 là không có. Nghề lớn có 729 dòng nên nhớ lại tới khi danh sách hoặc lời dẫn đổi.
func recipe(text:String) -> int:
	var rows:Array = view.crafting.list.rows
	if text!=asked or not is_same(rows,searched):
		asked = text
		searched = rows
		var row = pick(rows,rows.map(func(row): return row.name),text)
		answer = row.id if row else -1
	return answer

# Danh sách công thức đang là danh sách nào: số dòng và dòng đầu đủ phân biệt nghề và bộ lọc.
func roster() -> String:
	var rows:Array = view.crafting.list.rows
	return "%d %d"%[rows.size(),rows[0].id if rows else -1]

# Cuộn tới nút được gọi tên. Trả về mã của nút khi đã thấy trọn, 0 khi còn phải cuộn, -1 khi không có gì để cuộn tới.
func roll(name:String,text:String) -> int:
	var line := named(name,text)
	if name=="crafting.list":
		var id := recipe(text)
		if id<0:
			return -1
		if line and view.crafting.list.get_global_rect().grow(2).encloses(line.get_global_rect()):
			return id
		view.crafting.list.roll_to(id)
		return 0
	# Hội thoại vừa mở thì danh sách chưa xếp xong.
	if name!="dialogue.answers" or not line or line.get_index()>0 and line.position.y<=0:
		return -1
	if view.dialogue.scroll.get_global_rect().grow(2).encloses(line.get_global_rect()):
		return line.get_instance_id()
	view.dialogue.scroll.ensure_control_visible(line)
	return 0

# Vùng chứa vừa các câu trả lời, không tính khoảng trống bên dưới.
func answers() -> Array:
	var scroll:ScrollContainer = view.dialogue.scroll
	return [scroll,scroll.get_global_rect().intersection(view.dialogue.content.get_global_rect())] if scroll.is_visible_in_tree() else []

# Danh sách dài thì kéo dòng nhiệm vụ chính vào chỗ thấy được.
func show_quest():
	for node in view.team.mini.task_nodes.values():
		if node.item.get("main",false):
			view.team.mini.tasks.ensure_control_visible(node.card)

# Món cần mua có trong tiệm đang mở, kể cả khi người chơi kéo kệ cho nó khuất đi.
func on_shelf() -> bool:
	return view.shop.is_visible_in_tree() and view.shop.offers.any(func(offer): return offer.get("goal",0)>0)
