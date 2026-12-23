@tool
extends RefCounted

# Project a still frame onto the X/Z authoring plane. The player animates
# the camera around this neutral pose. None of these meshes are serialized.
static func backdrop(stage_id: int) -> Node3D:
	var path := "res://scenery/sector_%d.tscn" % clampi(stage_id,1,8)
	if not ResourceLoader.exists(path): return null
	var scene := (load(path) as PackedScene).instantiate()
	var plane := Node3D.new()
	for child in scene.get_children():
		if not child is MeshInstance3D: continue
		var projected := ArrayMesh.new()
		for i in child.mesh.get_surface_count():
			var data = child.mesh.surface_get_arrays(i)
			var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			for j in points.size():
				var p: Vector3 = child.transform * points[j]
				var view := (p-Vector3(0,-10,17.3205)).rotated(Vector3.RIGHT,-PI/6)
				var depth := maxf(0.1,-view.z)
				points[j] = Vector3(24*view.x/depth,-0.08-depth*0.016,-30*view.y/depth)
			data[Mesh.ARRAY_VERTEX] = points
			projected.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
			projected.surface_set_material(i,child.get_active_material(i))
		var display := MeshInstance3D.new()
		display.mesh = projected
		plane.add_child(display)
	scene.free()
	return plane
