extends RefCounted

static func run(portals):
	var maps := {"10":{}}
	var gate := [99,"Town",39,40,10,7,1330,2530,100]
	var other := [17,"Camp",40,39,10,5,520,180,80]
	var points := [gate,other,[-1,"Off",0,0,10],[8,"Missing",0,0,20]]
	portals.reset(true,points,maps,500)
	assert(portals.active==[gate,other] and portals.units.size()==2)
	var unit:Array = portals.units[0]
	assert(unit.slice(0,7)==[99,"portal","Town",39,40,0,false])
	var first:Dictionary = unit[7]
	var second:Dictionary = portals.units[1][7]
	var zones := PackedByteArray()
	zones.resize(16)
	zones[6] = 3
	zones[9] = 2
	portals.tick(699,zones,4)
	assert(first.tint==Color.WHITE and is_equal_approx(first.phase,0.199))
	portals.tick(700,zones,4)
	assert(first.tint.a==0.5 and second.tint==Color.WHITE)
	zones[6] = 0
	zones[9] = 1
	portals.tick(899,zones,4)
	assert(first.tint.a==0.5 and second.tint==Color.WHITE)
	portals.tick(900,zones,4)
	assert(first.tint==Color.WHITE and second.tint.a==0.5)
	portals.tick(1500,PackedByteArray(),4)
	assert(second.tint.a==0.5 and second.phase==0.0)
	portals.reset(false,points,maps,1600)
	portals.tick(2000,zones,4)
	assert(portals.active.is_empty() and portals.units.is_empty())
	# Reuse all three prewarmed visuals so a stale reference cannot hide in the idle queue.
	portals.reset(true,[gate,[17,"Return",80,39,10,4,350,260,100],[3,"Exit",90,60,10,6,150,260,100]],maps,2020)
	assert(is_same(portals.units[1][7],first) and is_same(portals.units[2][7],second))
	assert(unit[7]==null and unit[2]=="Town")
	portals.tick(2020,zones,4)
	var reused:Array = portals.units[1]
	assert(reused[2]=="Return" and reused[7].tint==Color.WHITE and reused[7].phase==0.0)
	portals.tick(2270,zones,4)
	assert(reused[7].tint==Color.WHITE and reused[7].phase==0.25)
	print("PASS portal lifecycle, destinations, idle clock and terrain opacity at 200 ms")
