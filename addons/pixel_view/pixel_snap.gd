class_name PixelSnap
extends Node
## Snaps the meshes under a parent to the pixel grid.

var _anchor: Node3D
var _meshes: Array[MeshInstance3D]


func _enter_tree() -> void:
	_anchor = get_parent() as Node3D
	_track(_anchor)
	RenderingServer.frame_pre_draw.connect(_snap)


func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(_snap)
	_apply_offset(Vector3.ZERO)
	_untrack(_anchor)


func _track(node: Node) -> void:
	if node == self:
		return

	if node is MeshInstance3D:
		_meshes.append(node)

	node.child_entered_tree.connect(_track)
	node.child_exiting_tree.connect(_untrack)

	# Add children that are already in the tree.
	for child in node.get_children(true):
		if child.is_inside_tree():
			_track(child)


func _untrack(node: Node) -> void:
	if node == self:
		return

	if node is MeshInstance3D:
		_meshes.erase(node)

	node.child_entered_tree.disconnect(_track)
	node.child_exiting_tree.disconnect(_untrack)

	# If PixelSnap itself leaves first, its siblings may still be in the tree.
	for child in node.get_children(true):
		if child.is_inside_tree():
			_untrack(child)


func _snap() -> void:
	if _meshes.is_empty() or not _anchor.is_visible_in_tree():
		return

	var origin := _anchor.get_global_transform_interpolated().origin
	_apply_offset(PixelView.world_snap_offset(origin))


func _apply_offset(offset: Vector3) -> void:
	# Apply the offset on RenderingServer to avoid affecting physics.
	# RenderingServer doesn't move children with their parent, so we shift each mesh.
	for mesh in _meshes:
		if not mesh.is_visible_in_tree():
			continue

		var snapped_transform := mesh.get_global_transform_interpolated().translated(offset)
		RenderingServer.instance_set_transform(mesh.get_instance(), snapped_transform)
