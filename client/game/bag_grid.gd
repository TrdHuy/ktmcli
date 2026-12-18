extends RefCounted

static var bag_grid_core := KtmBagGrid.new()

# List-based bag views follow the same slot order as the inventory grid.
# Retain row references so the caller can reconcile local selections by DB id.
# ktmcore/gameplay: the order and the filters come from ktmcore gameplay/bag
# BagGrid, which returns positions in goods.
static func rows(goods,items:Dictionary) -> Array:
	return Array(bag_grid_core.rows(goods,items)).map(func(i): return goods[i])

static func stock(goods,items:Dictionary) -> Dictionary:
	var result := {}
	for i in bag_grid_core.stock(goods,items):
		result[goods[i][1]] = goods[i]
	return result
