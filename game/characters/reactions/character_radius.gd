class_name CharacterRadius
extends RefCounted
## Reads a Character's radius from its collider, for wiring that measures gaps surface to
## surface (#224).


## The radius in metres of [param body]'s first [CollisionShape3D] child with a
## [SphereShape3D], or 0 when it has none or [param body] is null.
static func of(body: Node3D) -> float:
	if body == null:
		return 0.0
	for child in body.get_children():
		var collider := child as CollisionShape3D
		if collider == null:
			continue
		var sphere := collider.shape as SphereShape3D
		if sphere != null:
			return sphere.radius
	return 0.0
