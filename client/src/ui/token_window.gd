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
	return true

# Thiếu một node cần dùng thì bên gọi giữ bảng cũ.
func complete() -> bool:
	var pictures := [BADGE+"/Background",PRICE+"/Money Icon",PACK+PACK_PARTS[1],PACK+PACK_PARTS[2]]
	var letters := [NAME,PRICE+"/Label",PRICE+"/Item Price Text",LIMIT+"/Label",LIMIT+"/Item Limitation Text",CLOCK,
		BADGE+"/Limitation Text",TAB+"/Shop Name Text",PACK+PACK_PARTS[0],PACK+PACK_PARTS[3],PACK+PACK_PARTS[4]]
	return ([CLOSE,PREV,NEXT]+SECTIONS.values()).all(func(path): return buttons.has(path)) \
		and [PAGE,BALANCES[2]+"/Token Text",BALANCES[3]+"/Token Text"].all(func(path): return nodes.get(path) is Label) \
		and [BALANCES[2]+"/Icon",BALANCES[3]+"/Icon",PREV+"/Background",NEXT+"/Background"].all(func(path): return nodes.get(path) is TextureRect) \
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
	at(path+PACK_PARTS[2]).texture = textures.get("token_"+str(row.icon))
	write(path+PACK_PARTS[3],row.hint)
	write(path+PACK_PARTS[4],row.amount)
	return buttons[path]

# view.gd ghi số dư vào đây như với money_grid.gd.
func wallet(labels:Array,textures:Dictionary):
	for kind in BALANCES:
		# Cạnh số dư đã có hình đồng tiền, nên bỏ tên loại tiền đứng trước hai dấu cách như Unity.
		var value:String = Array(labels[kind].split("  ")).back() if kind<labels.size() else ""
		if at(BALANCES[kind]+"/Token Text").text!=value:
			write(BALANCES[kind]+"/Token Text",value)
		var icon:Texture2D = Money.sprite(kind,textures)
		if icon:
			at(BALANCES[kind]+"/Icon").texture = icon

func _process(delta:float):
	for pair in timers:
		pair[0].advance(delta)
		write(pair[1],pair[0].text)
	if timers.all(func(pair): return pair[0].timed_out):
		set_process(false)
