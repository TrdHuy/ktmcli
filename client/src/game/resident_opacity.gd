extends RefCounted

const Opacity = preload("opacity.gd")
var active := {}
var changes := {}
var next_sample := 0

# NPCs, gathering points and dynamic areas have no motion controller.
func replace(rows:Array,now:int):
	var keep := {}
	for row in rows:
		if row[6]:
			continue
		var id:int = row[0]
		var previous:Dictionary = active.get(id,{})
		if previous and previous.row[1]==row[1] and previous.row.size()==row.size() and (
				row.size()<8 or not row[7] is Array or is_same(previous.row[7],row[7])):
			previous.row = row
			keep[id] = previous
		else:
			keep[id] = {"row":row,"opacity":Opacity.new(now)}
	active = keep

func sample(now:int,zones:PackedByteArray,side:int):
	# Network updates can precede publication of the new population this frame.
	if changes:
		for id in changes:
			if active.has(id):
				active[id].opacity.concealed = changes[id]
		changes.clear()
	if now<next_sample:
		return
	next_sample = now+Opacity.INTERVAL
	for id in active:
		var record:Dictionary = active[id]
		var row:Array = record.row
		record.opacity.sample(now,Vector2(row[3],row[4]),zones,side)
		next_sample = mini(next_sample,record.opacity.next_sample)

# Bảng cho cảnh: mã -> [độ sâu, màu].
func looks() -> Dictionary:
	var result := {}
	for id in active:
		result[id] = [active[id].opacity.depth,active[id].opacity.tint(Color.WHITE)]
	return result

func tint(id:int) -> Color:
	return active[id].opacity.tint(Color.WHITE) if active.has(id) else Color.WHITE
