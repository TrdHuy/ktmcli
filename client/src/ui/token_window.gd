extends "prefab_view.gd"
# Bảng Kỳ Trân Các theo prefab UITokenShop: ba nút bên trái, hàng tab cửa hàng, lưới 9 món, số dư và số trang, trang nạp.
# File này chỉ biết tên node và cách hiện dữ liệu. Mua bán, phiếu giảm giá và số lượng nằm ở tokens.gd.

const Shelf = preload("token_shelf.gd")
const Money = preload("money_box.gd")
const Cell = preload("item_box.gd")

const CLOSE := "Frame/Button Close"
const LEFT := "Frame/Left Toggles Shop/"
# Số của từng nút trùng với tokens.gd.change().
const SECTIONS := {1:LEFT+"Toggle Token",2:LEFT+"Toggle Bound Token",3:LEFT+"Toggle Buy Store Product"}
const SHOP := "Frame/Token Shop Panel"
const TOP := SHOP+"/Top Panel/Scroll View"
const TAB := TOP+"/Viewport/Content/Toggle Shop Prefab"
const GRID := SHOP+"/Items Grid"
const ITEM := GRID+"/Item Prefab"
const BOX := ITEM+"/UIItemBox"
const BADGE := BOX+"/Limitation Box"
const INFO := ITEM+"/Item Info Box"
const NAME := INFO+"/Item Name Text"
const PRICE := INFO+"/Item Price Box"
const LIMIT := INFO+"/Item Limitation Box"
const BUY := ITEM+"/Button Buy"
const CLOCK := ITEM+"/Count Down Text"
# Loại tiền → ô số dư.
const BALANCES := {2:SHOP+"/Bottom Panel/Money Box/Token Box",3:SHOP+"/Bottom Panel/Money Box/Bound Token Box"}
const PAGER := SHOP+"/Bottom Panel/Pagination/"
const PREV := PAGER+"Button Previous Page"
const NEXT := PAGER+"Button Next Page"
const PAGE := PAGER+"Text Page Number"
const ARROWS := {PREV:["MainGame/TokenShop/Btn_Prev","MainGame/TokenShop/Btn_Prev_Disable"],
	NEXT:["MainGame/TokenShop/Btn_Next","MainGame/TokenShop/Btn_Next_Disable"]}
const PACKS := "Frame/Buy Store Product Panel"
const PACK_LIST := PACKS+"/Scroll View"
const PACK := PACK_LIST+"/Viewport/Content/Store Product Prefab"
const PACK_PARTS := ["/Product Name Text","/Mark Recommend","/Product Icon","/Product Hint Text","/Price Text"]
const COLUMNS := 3
# Mép trên của thẻ món tới dòng đầu, khi tên dài phải lấn lên trên.
const CARD_EDGE := 6.0
const TAGS := ["Ngày","Tuần","Số lượng","Thời gian"]
# UIToggleSprite của Toggle Shop Prefab.
const TAB_COLORS := [Color(1,0.92941177,0.7058824),Color(1,0.99777603,0)]
const PRICE_COLOR := Color("ffdf3d")
const OLD_COLOR := Color("ff0a0a")

var shops := HBoxContainer.new()
var packs := GridContainer.new()
var stamped := {}                                           # khung chứa → đường dẫn các bản sao trong đó
var timers := []

# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd.
const Kit = preload("kit.gd")
const Fit = preload("fit_text.gd")
const ART := Kit.RIMS+["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/nut_dong","chung/nut_nho","chung/o_dang_chon",
	"chung/tab_ngang","chung/tab_ngang_chon","chung/o_nhap","chung/mui_trai_doi","chung/mui_phai_doi","chung/khung_sang","chung/nut_chinh",
	"chung/dong","chung/bac","chung/khoa","hoat-dong/the_hang_vip","hoat-dong/gio_hang","hoat-dong/nhan_giam_gia","hoat-dong/nap_1",
	"hoat-dong/nap_2","hoat-dong/nap_3","hoat-dong/nap_4","hoat-dong/nap_5","hoat-dong/nap_6"]
const SHEET := "MainGame/TokenShop/"
var coins := {}

# Gọi trước build(). Bộ hình thiếu món nào thì giữ hình của prefab.
func ink(next:Kit):
	if not next or not next.ready(ART):
		return
	kit = next
	coins = kit.coins()
	for i in range(1,7):
		coins["token_icon_goi_%d"%i] = kit.image("hoat-dong/nap_%d"%i)
	skins = {"Frame":{},"MainGame/ItemBox/Left_Item":{},"MainGame/Bag/Input_VangBac":{"piece":"chung/o_nhap"},
		SHEET+"btn_close":{"piece":"chung/nut_dong"},SHEET+"Background_Item":{"piece":"chung/khung_sang","ratio":0.5},
		SHEET+"Background_goinap":{"piece":"hoat-dong/the_hang_vip","ratio":0.8},
		SHEET+"btn_muangay":{"piece":"chung/nut_chinh","text":"Mua ngay","size":31},
		SHEET+"btn_top_disable (2)":{"piece":"chung/tab_ngang"},SHEET+"btn_top_active":{"piece":"chung/tab_ngang_chon"}}
	for key in ["","_Disable"]:
		skins[SHEET+"Btn_Prev"+key] = {"piece":"chung/mui_trai_doi"}
		skins[SHEET+"Btn_Next"+key] = {"piece":"chung/mui_phai_doi"}
	for row in [["Btn_left_Dong_Disable","Btn_left_Dong_Active","Đồng"],["Btn_left_DongKhoa_Disable","Btn_left_DongKhoa_Active","Đồng\nKhóa"],
			["btn_napngay","btn_napngay_active","Nạp\nNgay"]]:
		skins[SHEET+row[0]] = {"piece":"chung/nut_nho","ratio":0.45,"text":row[2]}
		skins[SHEET+row[1]] = {"piece":"chung/o_dang_chon","ratio":0.45,"text":row[2],"tint":Color("ffe38a")}
	inks = {PACK+PACK_PARTS[0]:Color("ffe38a"),PACK+PACK_PARTS[3]:Kit.CREAM,PACK+PACK_PARTS[4]:Color("ffe38a"),BADGE+"/Limitation Text":Kit.CREAM}

# Tiền trên giấy là màu vàng nâu, màu đỏ để dành cho giá cũ.
func tone(path:String,color:Color) -> Color:
	var result := super(path,color)
	return Kit.GOLD if kit and result==Kit.ACCENT else result

# Tên bảng vẫn nằm trên cột trái, vì mép trên là hàng tab.
func decorate():
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var title := Label.new()
	title.text = "Kỳ\nTrân\nCác"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_constant_override("line_spacing",-14)
	kit.write(title,Kit.TITLE,58)
	at("Frame").add_child(Kit.place(title,Rect2(24,30,120,230)))
	at("Frame").add_child(kit.picture("hoat-dong/gio_hang",Rect2(24,270,120,120)))
	kit.backdrop(at("Frame"),"",Rect2(-10,-8,1771,1050),0,-22.0)

# Quà tặng kèm dài thì xuống hai dòng trong lòng thẻ.
func fold(line:Label,words:String):
	var area := Rect2(30,186,400,80)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_constant_override("line_spacing",-6)
	line.add_theme_font_size_override("font_size",Fit.points(kit.font(Kit.TEXT),words,area.size,32,18))
	line.position = area.position
	line.size = area.size

# Dải băng chéo ở góc trên trái, hình của bộ vẽ theo chiều ngược lại.
func ribbon(node:TextureRect):
	node.texture = kit.image("hoat-dong/nhan_giam_gia")
	node.flip_h = true

func build(panel:Dictionary) -> bool:
	mixed = [PRICE+"/Item Price Text"]
	if not super(panel) or not complete():
		return false
	for path in [PAGE,BALANCES[2]+"/Token Text",BALANCES[3]+"/Token Text"]:
		write(path,"")
	var row := ScrollContainer.new()
	row.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	shops.size_flags_vertical = SIZE_SHRINK_CENTER | SIZE_EXPAND
	shops.add_theme_constant_override("separation",roundi(specs[TAB.get_base_dir()].flow.gap))
	row.add_child(shops)
	seat(TOP,row)
	var list := ScrollContainer.new()
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	packs.columns = COLUMNS
	var gap:Array = specs[PACK.get_base_dir()].flow.gap
	packs.add_theme_constant_override("h_separation",roundi(gap[0]))
	packs.add_theme_constant_override("v_separation",roundi(gap[1]))
	list.add_child(packs)
	seat(PACK_LIST,list)
	set_process(false)
	if kit:
		decorate()
	return true

# Thiếu một node cần dùng thì bên gọi giữ bảng cũ.
func complete() -> bool:
	var pictures := [BADGE+"/Background",PRICE+"/Money Icon",PACK+PACK_PARTS[1],PACK+PACK_PARTS[2]]
	var letters := [NAME,PRICE+"/Label",PRICE+"/Item Price Text",LIMIT+"/Label",LIMIT+"/Item Limitation Text",CLOCK,
		BADGE+"/Limitation Text",TAB+"/Shop Name Text",PACK+PACK_PARTS[0],PACK+PACK_PARTS[3],PACK+PACK_PARTS[4]]
	return ([CLOSE,PREV,NEXT]+SECTIONS.values()).all(func(path): return buttons.has(path)) \
		and [PAGE,BALANCES[2]+"/Token Text",BALANCES[3]+"/Token Text"].all(func(path): return nodes.get(path) is Label) \
		and [BALANCES[2]+"/Icon",BALANCES[3]+"/Icon",PREV+"/Background",NEXT+"/Background"].all(func(path): return nodes.get(path) is TextureRect or nodes.get(path) is Panel) \
		and [SHOP,TOP,GRID,PACKS,PACK_LIST].all(func(path): return nodes.has(path)) \
		and [TAB,PACK].all(func(path): return specs.has(path) and specs[path.get_base_dir()].has("flow")) \
		and specs[GRID].has("flow") and [INFO,PRICE,LIMIT].all(func(path): return specs.get(path,{}).has("flow")) \
		and [BUY,BOX].all(func(path): return specs.get(path,{}).has("button")) and specs[TAB].has("toggle") and specs[PACK].has("button") \
		and pictures.all(func(path): return specs.get(path,{}).has("image")) and letters.all(func(path): return specs.get(path,{}).has("text"))

func empty(holder:Control):
	for path in stamped.get(holder,[]):
		discard(path,holder)
	stamped.erase(holder)

func put(template:String,holder:Control) -> String:
	var path := stamp(template,holder)
	stamped[holder] = stamped.get(holder,[])+[path]
	return path

func empty_all():
	for holder in [shops,packs,at(GRID)]:
		empty(holder)
	timers.clear()
	set_process(false)

func show_section(value:int):
	for key in SECTIONS:
		turn(SECTIONS[key],key==value)
	at(SHOP).visible = value!=3
	at(PACKS).visible = value==3

# Hàng tab tên cửa hàng, trả về các nút theo đúng thứ tự.
func show_shops(names:Array) -> Array:
	empty(shops)
	var found := []
	for title in names:
		var path := put(TAB,shops)
		write(path+"/Shop Name Text",title,TAB_COLORS[0])
		found.append(buttons[path])
	return found

# Prefab không gom các tab vào ToggleGroup, nên mỗi lần chọn phải tắt các tab còn lại.
func choose_shop(index:int):
	var tabs:Array = stamped.get(shops,[])
	for i in tabs.size():
		turn(tabs[i],i==index)
		write(tabs[i]+"/Shop Name Text",at(tabs[i]+"/Shop Name Text").text,TAB_COLORS[1 if i==index else 0])

func show_page(index:int,pages:int):
	write(PAGE,"%d/%d"%[index+1,pages])
	for pair in [[PREV,index>0],[NEXT,index+1<pages]]:
		enable(pair[0],pair[1])
		show_sprite(pair[0]+"/Background",ARROWS[pair[0]][0 if pair[1] else 1])
		if kit:
			at(pair[0]+"/Background").modulate.a = 1.0 if pair[1] else 0.35
	empty(at(GRID))
	timers.clear()
	set_process(false)

# Một món trong lưới. Trả về ô vật phẩm để xem chi tiết và nút Mua Ngay.
func add_offer(row:Dictionary,textures:Dictionary) -> Array:
	var holder := at(GRID)
	var place:int = stamped.get(holder,[]).size()
	var path := put(ITEM,holder)
	var gap:Array = specs[GRID].flow.gap
	var node := at(path)
	node.position = Vector2(place%COLUMNS,place/COLUMNS)*(node.size+Vector2(gap[0],gap[1]))
	var cell := Cell.new()
	for look in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		cell.add_theme_stylebox_override(look,StyleBoxEmpty.new())
	if face:
		cell.add_theme_font_override("font",face)
	if kit:
		kit.cell(cell)
		textures = textures.merged(coins,true)
	seat(inside(path,BOX),cell)
	cell.display(row.card,textures,false)
	show_limit(row,path)
	write(inside(path,NAME),row.name)
	show_price(row,textures,path)
	stack(inside(path,PRICE))
	stack(inside(path,LIMIT))
	stack(inside(path,INFO),specs[INFO].rect[1]-CARD_EDGE)
	return [cell,buttons[inside(path,BUY)]]

# Đường dẫn trong bản sao ứng với một node của mẫu.
static func inside(path:String,template:String) -> String:
	return path+template.substr(ITEM.length())

func show_limit(row:Dictionary,path:String):
	var badge:Control = at(inside(path,BADGE))
	badge.visible = row.limit>=0 and row.limit<TAGS.size()
	badge.move_to_front()
	at(inside(path,LIMIT)).visible = row.limit in [0,1,2]
	at(inside(path,CLOCK)).visible = row.limit==3
	if not badge.visible:
		return
	var tag:Control = at(inside(path,BADGE+"/Limitation Text"))
	var box:Array = specs[BADGE+"/Limitation Text"].rect     # cỡ thật của nhãn chưa đúng khi vừa nhân bản
	tag.pivot_offset = Vector2(box[2],box[3])/2
	tag.rotation_degrees = -45                              # prefab xoay chữ nằm theo cạnh chéo của nhãn
	if kit:
		ribbon(at(inside(path,BADGE+"/Background")))
		at(inside(path,BADGE+"/Background")).position -= Vector2(18,18)
	write(inside(path,BADGE+"/Limitation Text"),TAGS[row.limit])
	write(inside(path,LIMIT+"/Item Limitation Text"),str(row.remaining))
	if row.limit==3:
		var clock := Shelf.Sale.new()
		clock.start(row.duration_ms)
		timers.append([clock,inside(path,CLOCK)])
		write(inside(path,CLOCK),clock.text)
		set_process(true)

func show_price(row:Dictionary,textures:Dictionary,path:String):
	var icon:Texture2D = Shelf.payment_icon(row,textures)
	at(inside(path,PRICE+"/Money Icon")).texture = icon
	at(inside(path,PRICE+"/Money Icon")).visible = icon!=null
	# Có hình đồng tiền thì chỉ ghi số như Unity, không có thì ghi kèm tên loại tiền.
	var amount := Shelf.price(row)
	if icon:
		amount = str(row.shop.listing[12]) if row.shop.listing[11]>0 else row.display_prices[-1]
	var runs := [[amount,PRICE_COLOR]]
	if row.discount and row.guild_cost<=0 and row.shop.listing[11]<=0:
		runs.append_array([[" ",PRICE_COLOR],[row.old_text,OLD_COLOR,true]])
	write_runs(inside(path,PRICE+"/Item Price Text"),runs)

func add_pack(row:Dictionary,textures:Dictionary) -> Button:
	var path := put(PACK,packs)
	write(path+PACK_PARTS[0],row.name)
	at(path+PACK_PARTS[1]).visible = row.recommended
	if kit:
		textures = textures.merged(coins,true)
		ribbon(at(path+PACK_PARTS[1]))
		var tag := Label.new()
		tag.text = "Tiến cử"
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		kit.write(tag,Kit.TITLE,26,Kit.CREAM)
		at(path+PACK_PARTS[1]).add_child(Kit.place(tag,Rect2(-14,35,140,40)))
		tag.pivot_offset = tag.size/2
		tag.rotation_degrees = -45
	at(path+PACK_PARTS[2]).texture = textures.get("token_"+str(row.icon))
	write(path+PACK_PARTS[3],row.hint)
	if kit:
		fold(at(path+PACK_PARTS[3]),row.hint)
	write(path+PACK_PARTS[4],row.amount)
	return buttons[path]

# view.gd ghi số dư vào đây như với money_grid.gd.
func wallet(labels:Array,textures:Dictionary):
	for kind in BALANCES:
		# Cạnh số dư đã có hình đồng tiền, nên bỏ tên loại tiền đứng trước hai dấu cách như Unity.
		var value:String = Array(labels[kind].split("  ")).back() if kind<labels.size() else ""
		if at(BALANCES[kind]+"/Token Text").text!=value:
			write(BALANCES[kind]+"/Token Text",value)
		var icon:Texture2D = Money.sprite(kind,textures.merged(coins,true))
		if icon:
			at(BALANCES[kind]+"/Icon").texture = icon

func _process(delta:float):
	for pair in timers:
		pair[0].advance(delta)
		write(pair[1],pair[0].text)
	if timers.all(func(pair): return pair[0].timed_out):
		set_process(false)
