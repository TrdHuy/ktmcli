extends RefCounted

var started := false

func start(node:Node):
	if started:
		return
	started = true
	rebuild(node)

# Refresh nested minimum sizes before placing children, without waiting for
# the deferred container pass. Ignore non-UI targets.
static func rebuild(node:Node):
	if node is not Control:
		return
	for child in node.get_children():
		rebuild(child)
	node.update_minimum_size()
	if node is Container:
		node.notification(Container.NOTIFICATION_PRE_SORT_CHILDREN)
		node.notification(Container.NOTIFICATION_SORT_CHILDREN)
