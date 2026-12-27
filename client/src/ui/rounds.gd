extends Panel

const ItemBox = preload("item_box.gd")
const Markup = preload("markup.gd")
const ACTIONS := [0,2,-1,3,4]
const LABELS := ["Nhận thưởng","Đổi tiền","Thoát","Thử lại","Tiếp tục"]
const BUTTONS := [Vector2(1062,792),Vector2(1318,792),Vector2(803,903),Vector2(1062,903),Vector2(1318,903)]
const NO_AWARD := "Không có phần thưởng có thể nhận!"

var events := []
var cells := []
var prize := ItemBox.new()
var coins:Label
var guide := RichTextLabel.new()
var close := Button.new()
var confirm := preload("decision_popup.gd").new()
var actions := {}
var stage := -1
var pool := []
var pending := false
var exchange := 0
var warning := ""
const Kit = preload("kit.gd")
const ART := Kit.RIMS+["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/nut_dong","chung/nut_chinh","chung/nut_phu","chung/nut_nguy_hiem",
	"chung/nut_khoa","chung/khung_noi_dung","chung/duong_ke"]
var kit = null

func place(node:Control,rect:Rect2):
	add_child(node)
	node.position = rect.position
	node.size = rect.size

func label(text:String,rect:Rect2,tint:Color) -> Label:
	var tag := Label.new()
	place(tag,rect)
	tag.text = text
	tag.add_theme_color_override("font_color",tint)
	tag.add_theme_font_size_override("font_size",28)
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return tag

func _ready():
	hide()
	size = Vector2(1569,1022)
	place(close,Rect2(1469,0,100,100))
	close.pressed.connect(hide)
	visibility_changed.connect(close_dialog)
	label("Thuyết minh hoạt động:",Rect2(37,100,420,39),Color("06ff00"))
	place(guide,Rect2(37,139,1499,214))
	guide.bbcode_enabled = true
	guide.add_theme_font_size_override("normal_font_size",25)
	for i in 20:
		var cell := ItemBox.new()
		place(cell,Rect2(95+140*(i%10),434+140*floori(i/10.0),120,120))
		cell.pressed.connect(inspect.bind(cell))
		cells.append(cell)
	label("Phần thưởng có thể nhận:",Rect2(37,792,510,42),Color("ffea00"))
	place(prize,Rect2(565,792,120,120))
	prize.pressed.connect(inspect.bind(prize))
	label("Hoặc có thể đổi lấy:",Rect2(37,939,300,42),Color("81ecff"))
	coins = label("0",Rect2(313,939,97,42),Color("0fff00"))
	coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label("Tiền Du Long",Rect2(413,939,270,42),Color.YELLOW)
	for i in ACTIONS.size():
		var button := Button.new()
		place(button,Rect2(BUTTONS[i],Vector2(217,69)))
		button.pressed.connect(choose.bind(ACTIONS[i]))
		actions[ACTIONS[i]] = button
	add_child(confirm)
	confirm.dialog.accept.pressed.connect(leave)

func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	for tag in get_children():
		if tag is Label:
			kit.caption(tag,32,Kit.tone(tag.get_theme_color("font_color")))
			tag.add_theme_constant_override("outline_size",0)
	var shelf:Panel = kit.panel("chung/khung_noi_dung",Rect2(65,408,1440,312))
	add_child(shelf)
	move_child(shelf,0)
	kit.backdrop(self,"Du Long Các",Rect2(-20,0,size.x+40,size.y+20))
	kit.rule(self,Rect2(60,750,1450,20))
	kit.write(guide,Kit.TEXT,28)
	guide.add_theme_constant_override("line_separation",-9)
	kit.symbol(close,"chung/nut_dong",64)
	for i in ACTIONS.size():
		var plain:bool = ACTIONS[i] in [3,4]
		kit.button(actions[ACTIONS[i]],["chung/nut_chinh","chung/nut_chinh","chung/nut_nguy_hiem","chung/nut_phu","chung/nut_phu"][i],30,Kit.INK if plain else Kit.CREAM)
		actions[ACTIONS[i]].text = LABELS[i] if ACTIONS[i]!=-1 else "Rời khỏi"
	for cell in cells+[prize]:
		kit.cell(cell)

func layout(view:Vector2):
	scale = Vector2.ONE*minf(view.x/2230.0,view.y/1080.0)
	position = (view-size*scale)/2

func skin(button:Button,title:String,sheet:Texture2D,region:Rect2,inset:=0):
	button.text = "" if sheet else title
	for key in ["normal","pressed","hover","disabled"]:
		if not sheet:
			button.remove_theme_stylebox_override(key)
			continue
		var style := StyleBoxTexture.new()
		style.texture = sheet
		style.region_rect = region
		style.set_expand_margin_all(-inset)
		button.add_theme_stylebox_override(key,style)

func frame(sheet:Texture2D,instructions:String):
	if kit:
		guide.text = Kit.on_paper(Markup.colors(instructions))
		guide.scroll_to_line(0)
		return
	if sheet:
		var style := StyleBoxTexture.new()
		style.texture = sheet
		style.region_rect = Rect2(0,0,1569,1022)
		add_theme_stylebox_override("panel",style)
	else:
		remove_theme_stylebox_override("panel")
	skin(close,"Đóng",sheet,Rect2(1110,1024,63,63),18)
	for i in ACTIONS.size():
		skin(actions[ACTIONS[i]],LABELS[i],sheet,Rect2(222*i,1024,217,69))
	guide.text = Markup.colors(instructions)
	guide.scroll_to_line(0)

func close_dialog():
	if not visible:
		confirm.close()
		pending = false

func inspect(cell:ItemBox):
	if visible and cell.entry:
		events.append({"op":"inspect_item","row":cell.entry.source})

func leave():
	if confirm.confirmed() and visible and stage==2:
		events.append({"op":"rounds","action":-1})

func choose(code:int):
	if not visible or not actions.has(code) or actions[code].disabled:
		return
	if code==-1:
		confirm.confirm("Thông báo","Xác nhận thoát khỏi Du Long Các?",{"action":-1})
		return
	if (code==0 and stage!=0 and (stage!=1 or not pending)) or (code==2 and not pending):
		warning = NO_AWARD
		return
	if code==2 and exchange<=0:
		warning = "Không thể đổi Tiền Du Long với phần thưởng này!"
		return
	if code in [3,4] and pending:
		warning = "Hãy nhận phần thưởng hoặc đổi tiền trước!"
		return
	events.append({"op":"rounds","action":stage if code==0 else code})

func preview(pair:Array,items:Dictionary,icons:Dictionary,gear:Dictionary) -> Dictionary:
	var id := int(pair[0])
	var item:Dictionary = items.get(str(id),{})
	if not item:
		return {}
	var tile:String = item.get("IconBundleDir","")+"/"+item.get("Icon","")
	var source := {2:id,9:pair[1],10:1,12:100,13:int(item.get("Series",-1))}
	var equip:bool = item.get("IsEquip",false)
	var appearance:Dictionary = gear.get(id,{})
	return {"id":id,"name":item.Name,"count":pair[1],"source":source,"equip":equip,
		"strong":100 if equip else -1,"tier":appearance.get("tier",0),"blocked":appearance.get("blocked",false),
		"icon":icons.get(tile,icons.get("Icon/EquipIcon1.unity3d/hoicham",[]))}

func display(data:Dictionary,items:Dictionary,icons:Dictionary={},textures:Dictionary={},gear:Dictionary={},instructions:=""):
	if data.step!=0 and not visible:
		return
	stage = data.step
	confirm.close()
	exchange = 0
	match stage:
		0:
			if not visible:
				prize.display({},textures,false)
			frame(textures.get("rounds"),instructions)
			show()
			pool.clear()
			for pair in data.rows:
				var entry := preview(pair,items,icons,gear)
				if entry:
					cells[pool.size()].display(entry,textures,false)
					pool.append(pair)
					if pool.size()==cells.size():
						break
			for i in range(pool.size(),cells.size()):
				cells[i].display({},textures,false)
		1:
			var entry := preview(data.row,items,icons,gear)
			prize.display(entry,textures,false)
			pending = not entry.is_empty()
			exchange = data.coins
			if pending and data.remove:
				var index := pool.find(data.row)
				if index>=0:
					pool[index] = []
					cells[index].display({},textures,false)
		2:
			# The claimed item stays on screen, but no longer blocks a new round.
			pending = false
		_:
			hide()
			return
	coins.text = str(exchange)
	for code in actions:
		var active:bool = code in [[0],[0,2],[3,4,-1]][stage]
		actions[code].disabled = not active
		actions[code].modulate = Color.WHITE if active or kit else Color("c8c8c880")
