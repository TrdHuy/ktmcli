extends RefCounted

var levels := {}
var stones := {}

func load_items(goods:Dictionary):
	for key in goods:
		var item:Dictionary = goods[key]
		if item.Category==0 and item.Genre==18 and item.DetailType==1 and int(item.ParticularType) in [1,114]:
			stones[int(key)] = item
			levels[int(item.Level)*2+int(item.BindType)] = int(key)

func combine(rows:Array,bound:bool) -> Dictionary:
	var quote := {"fee":0,"low":-1,"high":-1,"lo":0,"hi":0}
	var total := 0
	for row in rows:
		if not stones.has(row[2]):
			return quote
		if row[10]==1:
			bound = true
		total += int(stones[row[2]].ItemValue)
	if total<=0:
		return quote
	for level in range(12,0,-1):
		var low:int = levels.get(level*2+int(bound),-1)
		if low<0 or stones[low].ItemValue>total:
			continue
		quote.fee = int(total/10.0)
		quote.low = low
		quote.high = levels.get((level+1)*2+int(bound),-1)
		if level>=12:
			quote.hi = 1
			break
		var left := int(stones[quote.high].ItemValue)-total
		var right := total-int(stones[low].ItemValue)
		quote.lo = probability(left,left+right)
		quote.hi = probability(right,left+right)
		break
	return quote

static func probability(weight:int,total:int) -> int:
	var scaled := Vector2(weight,0)*100.0/Vector2(total,1).x
	return floori(scaled.x+0.5)

var slots := {}
var bound := true

func selected() -> Array:
	var rows := []
	for i in 15:
		if slots.has(i):
			rows.append(slots[i])
	return rows

func add(row:Dictionary) -> String:
	if not stones.has(row[2]) or selected().any(func(item):return item[1]==row[1]):
		return ""
	for i in 15:
		if not slots.has(i):
			slots[i] = row
			return ""
	return "Túi Huyền Tinh đã đầy, không thể đặt thêm vào!"

func order(money:int,locked:int) -> Dictionary:
	var rows := selected()
	if not rows:
		return {"warning":"Hãy đặt vào Huyền Tinh!"}
	var quote := combine(rows,bound)
	if quote.fee<=0:
		return {"warning":"Hãy đặt vào tối thiểu 2 viên Huyền Tinh để tiến hành ghép!"}
	if (locked if bound else money)<quote.fee:
		return {"warning":("Bạc khóa" if bound else "Bạc")+" mang theo không đủ để ghép Huyền Tinh!"}
	return {"command":50048,"stones":rows.map(func(row):return row[1]),"currency":0 if bound else 1}

var stock := {}
var money := 0
var locked := 0

func sync(session:Dictionary):
	money = session.money
	locked = session.locked
	stock.clear()
	if session.goods is Array:
		for row in session.goods:
			if row[3]<0 and row[9]>0:
				stock[row[1]] = row

func view(items:Dictionary) -> Dictionary:
	var rows := selected()
	var ids := rows.map(func(row):return row[1])
	var result := {"slots":[],"bag":[],"bound":bound,"text":"Phí 0"}
	for id in stock:
		var item:Dictionary = items.get(str(stock[id][2]),{})
		if item and not ids.has(id):
			result.bag.append([item.Name,id if stones.has(stock[id][2]) else null])
	for i in 15:
		if slots.has(i):
			result.slots.append([stones[slots[i][2]].Name,i])
	var quote := combine(rows,bound)
	if quote.fee>0:
		result.text = "Phí %d"%quote.fee
		for key in [["low","lo"],["high","hi"]]:
			if stones.has(quote[key[0]]):
				result.text += "\n%s · %d%%"%[stones[quote[key[0]]].Name,quote[key[1]]]
	return result
