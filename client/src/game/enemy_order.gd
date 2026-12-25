extends RefCounted

static var battle_core := KtmBattle.new()

# Mono List.Sort switches from insertion sort to partitioning above 16 rows.
# A truncated distance difference can tie distinct values. Array.sort_custom
# neither models the same partitions nor guarantees this comparator's order.
# ktmcore/battle: the order comes from ktmcore gameplay/targeting.
static func sort(rows:Array):
	var distances := PackedFloat64Array()
	for row in rows:
		distances.append(row.distance)
	var ordered := []
	for index in battle_core.distance_order(distances):
		ordered.append(rows[index])
	rows.assign(ordered)

static func before(a:Dictionary,b:Dictionary) -> bool:
	return a.distance-b.distance<=-1.0

static func swap(rows:Array,i:int,j:int):
	var row:Dictionary = rows[i]
	rows[i] = rows[j]
	rows[j] = row

static func compare_swap(rows:Array,i:int,j:int):
	if before(rows[j],rows[i]):
		swap(rows,i,j)

static func sift(rows:Array,start:int,count:int,i:int):
	while 2*i+1<count:
		var child := 2*i+1
		if child+1<count and before(rows[start+child],rows[start+child+1]):
			child += 1
		if not before(rows[start+i],rows[start+child]):
			break
		swap(rows,start+i,start+child)
		i = child

static func order(rows:Array,lo:int,hi:int,depth:int):
	while lo<hi:
		var count := hi-lo+1
		if count<=16:
			if count==3:
				compare_swap(rows,lo,lo+1)
				compare_swap(rows,lo,hi)
				compare_swap(rows,lo+1,hi)
			else:
				for i in range(lo+1,hi+1):
					var j:int = i
					while j>lo and before(rows[j],rows[j-1]):
						swap(rows,j,j-1)
						j -= 1
			return
		if depth==0:
			for i in range((count>>1)-1,-1,-1):
				sift(rows,lo,count,i)
			for i in range(count-1,0,-1):
				swap(rows,lo,lo+i)
				sift(rows,lo,i,0)
			return
		depth -= 1
		var mid := lo+((hi-lo)>>1)
		compare_swap(rows,lo,mid)
		compare_swap(rows,lo,hi)
		compare_swap(rows,mid,hi)
		swap(rows,mid,hi-1)
		var left := lo
		var right := hi-1
		while true:
			left += 1
			right -= 1
			while before(rows[left],rows[hi-1]):
				left += 1
			while before(rows[hi-1],rows[right]):
				right -= 1
			if left>=right:
				break
			swap(rows,left,right)
		swap(rows,left,hi-1)
		order(rows,left+1,hi,depth)
		hi = left-1
