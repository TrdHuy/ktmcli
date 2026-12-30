extends "nut_phan_hoi.gd"
# nut_phan_hoi.gd chép nguyên từ UI/cong-cu/chuyen-dong của repo Sketch (KiemTheMobile#416), sửa ở đó trước rồi chép lại.
# Phần riêng của client: hình nằm ở node con của nút, nút chỉ có hình nhỏ hơn vùng chạm, và nút bị xoay.

# Vệt mực trong gói tới sau khi mở nội dung.
func ink(grain:Texture2D):
	for material in kho+rieng.values()+[khuon]+chay.map(func(row): return row.vl):
		material.set_shader_parameter("vet",grain)

# Node con không tự có hiệu ứng nên dùng chung vật liệu của nút trong lúc chạy.
static func share(node:Node,rows:Array):
	for child in node.get_children():
		if child is CanvasItem and not child.material and not child.use_parent_material:
			child.use_parent_material = true
			rows.append(child)
			share(child,rows)

func bat_dau(hinh:Control,loai:String,dang:String,cham:Vector2) -> Dictionary:
	var row := super(hinh,loai,dang,cham)
	if row and not row.has("con"):
		row.con = []
		share(hinh,row.con)
	return row

func tra(row:Dictionary):
	for node in row.get("con",[]):
		if is_instance_valid(node):
			node.use_parent_material = false
	super(row)
	if is_instance_valid(row.hinh):
		row.hinh.offset_transform_scale = Vector2.ONE

# Chỗ của hình trong nút. Meta "vung" là (cạnh, lệch xuống) khi hình nhỏ hơn vùng chạm.
static func area(hinh:Control) -> Rect2:
	var inner:Vector2 = hinh.get_meta("vung",Vector2.ZERO)
	return Rect2(hinh.size/2+Vector2(0,inner.y),Vector2.ZERO).grow(inner.x/2) if inner.x else Rect2(Vector2.ZERO,hinh.size)

func mac(vl:ShaderMaterial,loai:String,dang:String,hinh:Control):
	super(vl,loai,dang,hinh)
	var extent := area(hinh).size*hinh.get_global_transform().get_scale()
	vl.set_shader_parameter("bo",DANG[dang]*minf(extent.x,extent.y)*0.5)

# Nút đang bật mà bị dời chỗ thì viền sáng đi theo.
func follow(button:BaseButton):
	if rieng.has(hinh_cua(button)):
		dat_cho(rieng[hinh_cua(button)],hinh_cua(button))

func dat_cho(vl:ShaderMaterial,hinh:Control):
	var place := hinh.get_global_transform()*area(hinh)
	vl.set_shader_parameter("o",Vector4(place.position.x,place.position.y,place.size.x,place.size.y))
