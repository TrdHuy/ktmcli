extends RefCounted

static func offer(tab:Dictionary,row:Dictionary,item:Dictionary,funds:Array) -> Dictionary:
	var currency:int = tab[4]
	var old:int = item.get("Price",0)
	var price:int = old
	if currency in [2,3]:
		price = row[12]
	elif tab[5]>0:
		price = int(old*tab[5]/100.0)
	var limit := 0
	if row[10]>0 or row[11]>0:
		limit = 1000
	else:
		if currency in [0,1,2,3] and price>0:
			limit = int(funds[currency]/float(price))
		if row[13] not in [-1,3]:
			limit = mini(limit,row[14])
	return {"id":row[1],"name":item.get("Name",""),"price":price,"original":old,
		"discount":tab[5]>0,"maximum":limit,"exists":not item.is_empty()}

static func view(state:Dictionary,items:Dictionary,funds:Array) -> Dictionary:
	var tab:Dictionary = state.tab
	var offers := []
	if tab[3]:
		for row in tab[3]:
			offers.append(offer(tab,row,items.get(str(row[2]),{}),funds))
	return {"open":state.open,"name":tab[1],"currency":tab[4],"offers":offers,"returns":stock(tab[8],items,true)}

static func stock(goods,items:Dictionary,recover:bool) -> Array:
	var rows := []
	if goods is Array:
		for entry in goods:
			if not recover and (entry[3]>=0 or entry[9]<=0):
				continue
			var item:Dictionary = items.get(str(entry[2]),{})
			if not item:
				continue
			var enabled:bool = item.BindType<3 and not (item.IsEquip and entry[4]>0)
			rows.append({"id":entry[1],"name":item.Name,"amount":entry[9],"locked":entry[10]==1,
				"price":maxi(1,item.Price),"allowed":recover or enabled})
	return rows
