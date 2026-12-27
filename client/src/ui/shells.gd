extends Control

const OPTIONS := [2,10,50]
var launch := Button.new()
var panel := Panel.new()
var board := TextureRect.new()
var close := Button.new()
var bets := []
var status := RichTextLabel.new()
var owned := Label.new()
var award := RichTextLabel.new()
var actions := {}
var history := RichTextLabel.new()
var log_rows := []
var events := []
var highlights := []
var trails := []
var placeholders := []
var flashes := []
var prizes := []
var stars := []
var borders := []
var labels := []
var rates := {}
var current := -1
var revision := -1
var sheet:Texture2D
var headers := []
const Kit = preload("kit.gd")
const ART := ["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/nut_dong","chung/nut_nguy_hiem","chung/nut_chinh","chung/nut_phu",
	"chung/nut_khoa","chung/tab_ngang","chung/tab_ngang_chon","chung/khung_noi_dung","chung/khung_toi","chung/o_thuong","chung/o_dang_chon","chung/o_nhap",
	"chung/sao_vang","chung/nhan_nho","chung/bac","chung/dong","chung/khoa","nhan-vat/huyen_tinh","hoat-dong/thuoc_mau","hoat-dong/ruong_qua","hoat-dong/vo_so"]
# Hình trong 22 ô của vòng quay, theo thứ tự ô, và số hình vẽ trong ô: trước đây nằm sẵn trong ảnh nền.
const PRIZES := {"l":"hoat-dong/thuoc_mau","b":"chung/bac","d":"chung/dong","t":"nhan-vat/huyen_tinh","r":"hoat-dong/ruong_qua"}
const WHEEL := "l1 b3 b1 r1 l2 b1 t3 t1 d1 l1 b2 t1 d3 d1 r1 t2 d1 l3 l1 b1 t1 d2"
var kit = null

func place(node:Control,x:int,y:int,w:int,h:int):
	board.add_child(node)
	node.size = Vector2(w,h)
	node.position = Vector2(x-93,y-45)-node.size/2

func title(text:String,x:int,y:int):
	var line := Label.new()
	line.text = text
	line.add_theme_font_size_override("font_size",30)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.modulate = Color("fff000")
	place(line,x,y,356,48)
	headers.append(line)

func _ready():
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(launch)
	launch.position = Vector2(800,180)
	launch.size = Vector2(126,45)
	launch.text = "Vỏ sò"
	launch.pressed.connect(request.bind(0))
	add_child(panel)
	panel.add_child(board)
	board.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	board.size = Vector2(1734,990)
	board.scale = Vector2.ONE*2.0/3
	panel.size = board.size*board.scale
	panel.hide()
	close.pressed.connect(panel.hide)
	place(close,1753,95,64,64)
	title("Lịch sử quay",388,202)
	title("Số vỏ sò hiện có",1608,176)
	place(owned,1608,238,312,82)
	owned.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	owned.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	owned.add_theme_font_size_override("font_size",30)
	owned.modulate = Color("fffc00")
	place(history,388,622,356,740)
	history.scroll_following = true
	history.add_theme_font_size_override("normal_font_size",27)
	for line in [award,status]:
		line.bbcode_enabled = true
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.scroll_active = false
		line.add_theme_color_override("default_color",Color("fff000"))
		line.add_theme_font_size_override("normal_font_size",25)
		line.add_theme_color_override("font_outline_color",Color.BLACK)
		line.add_theme_constant_override("outline_size",5)
	place(status,1015,311,520,84)
	place(award,1015,667,520,110)
	var group := ButtonGroup.new()
	for i in 3:
		var toggle := Button.new()
		toggle.toggle_mode = true
		toggle.button_group = group
		toggle.text = "%d Vỏ sò"%OPTIONS[i]
		toggle.add_theme_font_size_override("font_size",30)
		toggle.toggled.connect(bet_changed.bind(i))
		place(toggle,722+i*294,928,237,92)
		bets.append(toggle)
		var action := Button.new()
		place(action,1608,[631,787,913][i],314 if not i else 308,163 if not i else 108)
		action.pressed.connect(request.bind(i+1))
		actions[i+1] = action
	for i in 6:
		var y := 384+i*41
		var border := TextureRect.new()
		place(border,1014,y,494,41)
		borders.append(border)
		var rank := Control.new()
		place(rank,873,y,204,32)
		for j in i+1:
			var star := TextureRect.new()
			star.position = Vector2(j*34,0)
			star.size = Vector2(34,32)
			rank.add_child(star)
		stars.append(rank)
		var line := Label.new()
		line.clip_text = true
		line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.add_theme_font_size_override("font_size",26)
		line.add_theme_constant_override("outline_size",5)
		line.add_theme_color_override("font_outline_color",Color.BLACK)
		line.add_theme_color_override("font_color",Color("63ff00"))
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		place(line,1116,y,270,41)
		prizes.append(line)
	for i in 22:
		var x := mini(i,6) if i<=11 else maxi(17-i,0)
		var y := clampi(i-6,0,5) if i<=17 else 22-i
		var label := Label.new()
		label.text = str(i+1)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		place(label,668+x*116,216+y*116,112,112)
		placeholders.append(label)
		for layer in [trails,highlights]:
			var mark := TextureRect.new()
			place(mark,668+x*116,216+y*116,112,112)
			mark.modulate.a = 0
			layer.append(mark)
		flashes.append(null)

func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	panel.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	var goods := []                                          # hình trong ô, nằm trên ô sáng
	var cells := []                                          # nền các phần, nằm dưới mọi thứ có sẵn
	cells.append(kit.panel("chung/khung_noi_dung",Rect2(78,116,430,856)))
	cells.append(kit.panel("chung/khung_toi",Rect2(637,233,572,456)))
	var prizes_in := WHEEL.split(" ")
	for i in highlights.size():
		var area:Rect2 = highlights[i].get_rect()
		cells.append(kit.panel("chung/o_thuong",area,0.36))
		var count := prizes_in[i].substr(1).to_int()
		for j in count:
			var extent:float = [78,60,54][count-1]
			var shift := Vector2((j-(count-1)/2.0)*[0,34,25][count-1],0 if count<3 else (12 if j!=1 else -14))
			goods.append(kit.picture(PRIZES[prizes_in[i][0]],Rect2(area.get_center()+shift-Vector2.ONE*extent/2,Vector2.ONE*extent)))
			if prizes_in[i][0]=="d":                                 # giải đồng là đồng khóa
				goods[-1].texture = kit.bound(PRIZES.d)
		placeholders[i].hide()
		for mark in [trails[i],highlights[i]]:
			mark.add_child(kit.panel("chung/o_dang_chon",Rect2(Vector2.ZERO,area.size),0.36))
	for i in cells.size():
		board.add_child(cells[i])
		board.move_child(cells[i],i)
	for picture in goods:
		board.add_child(picture)
	kit.backdrop(board,"Bảo Rương",Rect2(Vector2.ZERO,board.size))
	board.add_child(kit.picture("hoat-dong/vo_so",Rect2(1435,250,160,160)))
	for line in headers:
		line.modulate = Color.WHITE
		kit.write(line,Kit.TITLE,36)
	owned.modulate = Color.WHITE
	kit.write(owned,Kit.TEXT,38)
	owned.add_theme_stylebox_override("normal",kit.box("chung/o_nhap"))
	kit.write(history,Kit.TEXT,31)
	kit.scrollbar(history.get_v_scroll_bar())
	for line in [status,award]:
		kit.write(line,Kit.TEXT,32,Kit.CREAM)
	kit.symbol(close,"chung/nut_dong",64)
	kit.button(actions[1],"chung/nut_nguy_hiem",54)
	kit.button(actions[2],"chung/nut_phu",40,Kit.INK)
	kit.button(actions[3],"chung/nut_chinh",40)
	for i in 3:
		actions[i+1].text = ["Bắt đầu","Lãnh thưởng","Lãnh vỏ sò"][i]
		kit.tab(bets[i],34)
	for i in prizes.size():
		kit.write(prizes[i],Kit.TEXT,31,Color("63ff00"))
		prizes[i].position.y -= 5
		borders[i].add_child(kit.panel("chung/nhan_nho",Rect2(Vector2.ZERO,borders[i].size)))
		for star in stars[i].get_children():
			star.texture = kit.image("chung/sao_vang")
			star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

func region(x:int,y:int,w:int,h:int) -> AtlasTexture:
	var part := AtlasTexture.new()
	part.atlas = sheet
	part.region = Rect2(x,y,w,h)
	return part

func skin(button:Button,normal:Texture2D,alt:Texture2D,caption:String):
	if not button.toggle_mode:
		button.text = "" if sheet else caption
	for mode in ["normal","hover","pressed","hover_pressed","disabled"]:
		if not sheet:
			button.remove_theme_stylebox_override(mode)
			continue
		var style := StyleBoxTexture.new()
		var selected:bool = mode in ["pressed","hover_pressed"] if button.toggle_mode else mode=="disabled"
		style.texture = alt if selected else normal
		button.add_theme_stylebox_override(mode,style)

func artwork(texture:Texture2D):
	if kit:
		return
	sheet = texture
	if sheet:
		panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
		board.texture = region(0,0,1734,990)
		var background := StyleBoxTexture.new()
		background.texture = region(1356,990,312,82)
		owned.add_theme_stylebox_override("normal",background)
	else:
		board.texture = null
		panel.remove_theme_stylebox_override("panel")
		owned.remove_theme_stylebox_override("normal")
	skin(close,region(1356,1072,64,64),null,"Đóng")
	skin(actions[1],region(0,990,314,163),region(314,990,314,163),"Bắt đầu")
	skin(actions[2],region(628,990,308,108),region(628,1098,308,108),"Lãnh thưởng")
	skin(actions[3],region(936,990,308,108),region(936,1098,308,108),"Lãnh vỏ sò")
	for toggle in bets:
		skin(toggle,region(237,1153,237,92),region(0,1153,237,92),"")
	for border in borders:
		border.texture = region(0,1245,494,41)
	for rank in stars:
		for star in rank.get_children():
			star.texture = region(1420,1072,34,32)
	for label in placeholders:
		label.visible = not sheet
	var mark:Texture2D = region(1244,990,112,112)
	if not sheet:
		var fallback := Image.create(112,112,false,Image.FORMAT_RGBA8)
		fallback.fill(Color(1,0.8,0,0.6))
		mark = ImageTexture.create_from_image(fallback)
	for cell in highlights+trails:
		cell.texture = mark

func selected() -> int:
	for i in bets.size():
		if bets[i].button_pressed:
			return OPTIONS[i]
	return 0

func bet_changed(on:bool,index:int):
	if not on:
		return
	award.text = "Cược [color=green]%d[/color] vỏ sò."%OPTIONS[index]
	refresh_stages()

func request(action:int):
	events.append({"op":"shells","action":action,"bet":selected()})

func layout(view:Vector2):
	size = view
	panel.position = (view-panel.size)/2

func display(data:Dictionary,opening:bool,textures:Dictionary={}):
	if opening:
		artwork(textures.get("shells"))
		for i in trails.size():
			stop(i)
		panel.show()
		log_rows.clear()
		history.clear()
		bets[OPTIONS.find(data.bet)].button_pressed = true
		rates = data.get("rates",{})
	for toggle in bets:
		toggle.disabled = not data.enabled[0]
	for i in actions:
		actions[i].disabled = not data.enabled[i]
	highlight(data.pos,data.get("turning",false))
	status.text = "Hệ thống hiện tích trữ [color=green]%d[/color] vỏ sò."%data.storage
	owned.text = str(data.owned)
	if opening or revision!=data.get("revision",0):
		revision = data.get("revision",0)
		award.text = data.reward
		labels = data.get("stages",[])
		current = data.stage
		refresh_stages()
	if log_rows!=data.history:
		log_rows = data.history.duplicate()
		history.clear()
		history.append_text(Kit.on_paper("\n".join(log_rows)) if kit else "\n".join(log_rows))

func refresh_stages():
	var quantity:int = rates.get("Bet_%d"%selected(),1)
	for i in prizes.size():
		var line:Label = prizes[i]
		line.visible = i<labels.size()
		stars[i].visible = line.visible
		borders[i].visible = line.visible and i==current
		if line.visible:
			line.text = "%s x%d"%[labels[i],quantity]

func stop(i:int):
	if flashes[i]!=null and flashes[i].is_valid():
		flashes[i].kill()
	trails[i].modulate.a = 0

func highlight(index:int,turning:bool):
	for i in highlights.size():
		highlights[i].modulate.a = 1.0 if i==index and not turning else 0.0
	if turning and index>=0 and index<trails.size():
		stop(index)
		var light:TextureRect = trails[index]
		light.modulate.a = 1
		flashes[index] = light.create_tween()
		flashes[index].tween_property(light,"modulate:a",0.0,0.5)
