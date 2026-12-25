extends RefCounted

# Pure projections of the original response models. The caller supplies time,
# role level and price-list data, never an engine or loader reference.
static func flagged(words:Array,bit:int) -> bool:
	var index := bit>>5
	return index>=0 and index<words.size() and (int(words[index])&(1<<(bit%32)))!=0

static func reward_bit(index:int,by_level:bool,badge:bool) -> int:
	# Badge positions start at one. Only the login badge subtracts one.
	if by_level:
		return index*2+1
	return mini(index-int(badge),31)

static func reward_state(rows:Array,progress:int,flags:Array,id:int,by_level:bool) -> Dictionary:
	var result := {"available":false,"state":0}
	for i in rows.size():
		var row:Dictionary = rows[i]
		if progress<row[2]:
			continue
		if not flagged(flags,reward_bit(i+1,by_level,true)):
			result.available = true
		if id==row[1] and result.state==0:
			result.state = 2 if flagged(flags,reward_bit(id,by_level,false)) else 1
	return result

static func online(record:Dictionary,received:int,now:int) -> Dictionary:
	var seconds:int = record[4]
	var rows:Array = record[3]
	var current := 2147483647
	var upcoming := 2147483647
	var elapsed := ((now-received)<<32)>>32
	for step in rows:
		# Unity compares the next step ID with seconds, not with the claimed ID.
		if step[1]>seconds:
			upcoming = mini(upcoming,step[1])
		if step[1]>record[5] and seconds>step[2]:
			current = mini(current,step[1])
	var selected = null
	if current<=rows.size():
		for step in rows:
			if step[1]==current:
				selected = step
				break
	@warning_ignore("integer_division")
	var displayed := seconds+elapsed/1000
	return {"seconds":displayed,"available":current!=2147483647,"info":selected,
		"next":upcoming if upcoming<=rows.size() else -1,
		"current":current if current<=rows.size() else -1}

static func week(record:Dictionary) -> Dictionary:
	var result := {"available":record[4]>record[5]+1,"info":null}
	if result.available:
		for step in record[1]:
			if step[3]==record[5]+1:
				result.info = step
				break
	return result

static func parsed(text:String):
	text = text.strip_edges()
	if not text.is_valid_int():
		return null
	var number := text.to_int()
	return number if number>=-2147483648 and number<=2147483647 else null

static func received(text:String,index:int) -> Array:
	var entries := text.split("|")
	if index<0 or index>=entries.size():
		return [false,-1,-1]
	var pair := entries[index].split(",")
	if pair.size()!=2:
		return [false,-1,-1]
	var id = parsed(pair[0])
	if id==null:
		return [false,-1,-1]
	var amount = parsed(pair[1])
	return [false,id,-1] if amount==null else [true,id,amount]

static func items(text:String) -> Array:
	var result := []
	for entry in text.split("|"):
		var pair := entry.split(",")
		if pair.size()<2:
			continue
		var id = parsed(pair[0])
		var amount = parsed(pair[1])
		if id!=null and amount!=null:
			result.append([id,amount])
	return result

static func day_state(record:Dictionary,day:int):
	var states = record[3]
	if not states:
		return 2
	if day<0:
		return 1
	if day>record[2]:
		return 2
	if day==record[2] and states.length()<day:
		return 0
	return states.unicode_at(day-1)-48 if day>0 and day<=states.length() else null

static func set_day(record:Dictionary,day:int,value:int):
	var states = record[3]
	if states and day>=1 and day<=states.length():
		record[3] = states.left(day-1)+str(value)+states.substr(day)

static func quote_price(tab:Dictionary,item:Dictionary,prices:Dictionary) -> Dictionary:
	var listed:int = prices.get(item[2],0)
	var discount:int = tab[5]
	var price := listed
	if tab[4] in [2,3]:
		price = item[12]
	elif discount>0:
		@warning_ignore("integer_division")
		price = (((listed*discount)<<32)>>32)/100
	return {"original":listed,"price":price,"discount":discount>0}

static func hint(text) -> bool:
	return text is String and text.get_slice(":",0).split(",").has("1")
