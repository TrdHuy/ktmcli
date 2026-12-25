extends RefCounted

# Map graph ties move toward the root, with the right child winning a draw.
# This differs from the cell grid search, where equal costs never swap.
var ids:Array[int] = []
var indices := {}
var weights := {}
var descending:bool

func _init(reverse:bool=false):
	descending = reverse

func before(a:int,b:int) -> bool:
	return weights[a]>=weights[b] if descending else weights[a]<=weights[b]

func place(index:int,id:int):
	ids[index] = id
	indices[id] = index

func append(id:int,weight:int):
	indices[id] = ids.size()
	ids.append(id)
	update(id,weight)

func update(id:int,weight:int):
	var index:int = indices[id]
	weights[id] = weight
	while index>0:
		var parent := (index-1)>>1
		if not before(id,ids[parent]):
			break
		place(index,ids[parent])
		index = parent
	place(index,id)

func at(index:int):
	return ids[index] if index>=0 and index<ids.size() else null

func pop():
	if ids.is_empty():
		return null
	var first := ids[0]
	indices.erase(first)
	var last:int = ids.pop_back()
	if not ids.is_empty():
		var i := 0
		while i*2+1<ids.size():
			var child := i*2+1
			if child+1<ids.size() and before(ids[child+1],ids[child]):
				child += 1
			if not before(ids[child],last):
				break
			place(i,ids[child])
			i = child
		place(i,last)
	return first
