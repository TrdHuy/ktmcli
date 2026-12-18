extends Node

# Optional host outside the replaceable scene. The owner supplies only
# nodes meant to survive a transition. No host is installed at startup.
func keep(node:Node,initially_disabled:=false):
	if not is_instance_valid(node) or node==self or node.is_ancestor_of(self) or is_ancestor_of(node):
		return
	if node.get_index()>=0:
		node.reparent(self)
	else:
		add_child(node)
	if initially_disabled:
		node.process_mode = Node.PROCESS_MODE_DISABLED
		if node is CanvasItem or node is Node3D:
			node.hide()
