class_name MeshMerge
extends RefCounted


## Combines every visible triangle surface under `root` into one mesh per material.
## Collapses imported GLB cars (100+ mesh nodes) into a handful of draw calls.
static func merge_visible(root: Node3D, base: Node3D) -> Node3D:
	var merged := Node3D.new()
	merged.name = "MergedSurfaces"
	var builders: Dictionary = {}
	var materials: Dictionary = {}
	# Bake into `base` space so the model's own scale/rotation/offset survive.
	var to_base: Transform3D = base.global_transform.affine_inverse()
	_collect(root, to_base, builders, materials)

	for key in builders.keys():
		var tool: SurfaceTool = builders[key]
		var mesh: ArrayMesh = tool.commit()
		if mesh == null:
			continue
		var instance := MeshInstance3D.new()
		instance.name = "Merged_" + str(key)
		instance.mesh = mesh
		instance.material_override = materials[key]
		merged.add_child(instance)
	return merged


static func _collect(
	node: Node,
	to_base: Transform3D,
	builders: Dictionary,
	materials: Dictionary
) -> void:
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		# Use the node's own visibility, not is_visible_in_tree(): ghost rivals are
		# rebuilt while their root is hidden in the garage, and an invisible
		# ancestor must not strip the whole body merge down to the wheels.
		if mesh_instance.visible and mesh_instance.mesh != null:
			var relative: Transform3D = to_base * mesh_instance.global_transform
			for surface in range(mesh_instance.mesh.get_surface_count()):
				var primitive: int = mesh_instance.mesh.surface_get_primitive_type(surface)
				if primitive != Mesh.PRIMITIVE_TRIANGLES:
					continue
				var material: Material = mesh_instance.get_active_material(surface)
				var key: String = str(material.get_instance_id()) if material != null else "0_none"
				if not builders.has(key):
					var tool := SurfaceTool.new()
					tool.begin(Mesh.PRIMITIVE_TRIANGLES)
					builders[key] = tool
					materials[key] = material
				var surface_tool: SurfaceTool = builders[key]
				surface_tool.append_from(mesh_instance.mesh, surface, relative)
	for child in node.get_children():
		_collect(child, to_base, builders, materials)
