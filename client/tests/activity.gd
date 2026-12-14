extends RefCounted

static func inputs(row:Dictionary,index:int) -> Dictionary:
	var rows := []
	var weekly := []
	var steps := []
	for id in range(1,21):
		rows.append({1:id,2:id})
		weekly.append({2:id*10,3:id})
		steps.append({1:id,2:2*id})
	var flags := ["1,0:2","11:1","0,1","0:1",null]
	return {"rows":rows,"week":{1:weekly,4:int(row.days),5:int(row.claimed)},
		"online":{3:steps,4:int(row.seconds),5:int(row.claimed)},
		"month":{2:5,3:"" if index%3==0 else "1200"},
		"prices":{} if index%3==0 else {5:113},"tab":{4:int(row.money),5:int(row.discount)},
		"hints":[flags[index%5],flags[(index+1)%5],flags[(index+2)%5],flags[(index+3)%5]]}
