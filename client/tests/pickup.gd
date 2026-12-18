extends RefCounted

static func run(loot):
	var hero := Vector2.ZERO
	var items := {"8":{"IsEquip":true},"9":{"IsEquip":false}}
	var drops := {1:{2:1,3:30,4:40,5:8,10:3},2:{2:2,3:20,4:0,5:385},3:{2:3,3:10,4:0,5:9}}
	var options := {1:true,2:50,3:true,4:2,5:true,6:2,10:false}
	assert(loot.nearest(0,hero,drops,items,null,options,false,true)==-1)
	assert(loot.nearest(1,hero,drops,items,null,options,true,false)==-1)
	loot.selling = true
	assert(loot.nearest(2,hero,drops,items,null,options)==-1)
	loot.selling = false
	assert(loot.nearest(3,hero,drops,items,null,options)==1 and loot.blocked_until==403)
	assert(loot.nearest(502,hero,drops,items,null,options)==-1)
	assert(loot.nearest(503,hero,drops,items,null,options)==1)
	drops[1][10] = 2
	assert(loot.nearest(1003,hero,drops,items,null,options)==-1)
	drops[2][5] = 386
	assert(loot.nearest(1503,hero,drops,items,null,options)==2)
	options[10] = true
	assert(loot.nearest(2003,hero,drops,items,null,options)==3)
	options[1] = false
	assert(loot.nearest(2503,hero,drops,items,null,options)==-1)
	options[1] = true
	assert(loot.nearest(2504,hero,{},items,null,options)==-1)
	assert(loot.nearest(3003,hero,drops,items,null,options)==-1)
	var goods := []
	for i in 100:
		goods.append({3:-1})
	assert(loot.nearest(3004,hero,drops,items,goods,options)==-1)
	goods[0][3] = 0
	drops[2][3] = 10
	assert(loot.nearest(3504,hero,drops,items,goods,options)==2)
	options[3] = false
	assert(loot.nearest(4004,hero,drops,items,goods,options)==3)
	drops[3][3] = 51
	assert(loot.nearest(4504,hero,drops,items,goods,options)==-1)
	assert(loot.accepts({5:99999},{},options))
	print("PASS combat-only pickup, stationary checks, timing, retry, capacity and nearest eligible item")
