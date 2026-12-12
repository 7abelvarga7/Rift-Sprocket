extends RefCounted
## Estimate submitted geometry before culling. Only a rendering device can measure draws.
static func batches(root: Node) -> int:
	if root is Node3D and not root.visible: return 0
	var count := int(root is GeometryInstance3D)
	for child in root.get_children():
		count += batches(child)
	return count
