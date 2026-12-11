extends RefCounted
## Builds one mesh from simple painted parts (boxes, capsules, spheres, cones).
## Every part keeps its colour in the vertex colours, so a whole model is one mesh and one draw call.

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var idx := PackedInt32Array()


static func hex(h: int) -> Color:
	return Color8((h >> 16) & 255, (h >> 8) & 255, h & 255)


func add(prim: PrimitiveMesh, col: int, pos: Vector3, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE):
	var b := Basis.from_euler(rot) * Basis.from_scale(scl)
	var xf := Transform3D(b, pos)
	var nb := b.inverse().transposed()
	var a: Array = prim.get_mesh_arrays()
	var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var pn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var pi: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var base := v.size()
	var colr := hex(col)
	for i in range(pv.size()):
		v.append(xf * pv[i])
		n.append((nb * pn[i]).normalized())
		c.append(colr)
	for k in range(pi.size()):
		idx.append(base + pi[k])
	return self


func box(w: float, h: float, d: float, col: int, pos: Vector3, rot: Vector3 = Vector3.ZERO):
	var m := BoxMesh.new()
	m.size = Vector3(w, h, d)
	return add(m, col, pos, rot)


## a cylinder standing on the y axis; rot turns it (Vector3(PI / 2, 0, 0) lays it along z)
func cyl(r: float, h: float, col: int, pos: Vector3, rot: Vector3 = Vector3.ZERO, seg: int = 10, r2: float = -1.0):
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r if r2 < 0.0 else r2
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	return add(m, col, pos, rot)


func cone(r: float, h: float, col: int, pos: Vector3, rot: Vector3 = Vector3.ZERO, seg: int = 10):
	var m := CylinderMesh.new()
	m.top_radius = 0.0
	m.bottom_radius = r
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	m.cap_top = false
	return add(m, col, pos, rot)


func sph(r: float, col: int, pos: Vector3, seg: int = 12, rings: int = 6, scl: Vector3 = Vector3.ONE):
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = seg
	m.rings = rings
	return add(m, col, pos, Vector3.ZERO, scl)


func hemi(r: float, col: int, pos: Vector3, seg: int = 14, scl: Vector3 = Vector3.ONE):
	var m := SphereMesh.new()
	m.radius = r
	m.height = r
	m.is_hemisphere = true
	m.radial_segments = seg
	m.rings = 4
	return add(m, col, pos, Vector3.ZERO, scl)


func caps(r: float, h: float, col: int, pos: Vector3, rot: Vector3 = Vector3.ZERO, seg: int = 10):
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = maxf(h, r * 2.0 + 0.001)
	m.radial_segments = seg
	m.rings = 3
	return add(m, col, pos, rot)


func torus(r: float, t: float, col: int, pos: Vector3, rot: Vector3 = Vector3.ZERO, seg: int = 12, rseg: int = 4):
	var m := TorusMesh.new()
	m.inner_radius = r - t
	m.outer_radius = r + t
	m.rings = seg
	m.ring_segments = rseg
	return add(m, col, pos, rot)


## soft shading baked in: lower parts a little darker, so the toys read as solid
func shade_y(y0: float, y1: float, lo: float):
	for i in range(v.size()):
		var t := clampf((v[i].y - y0) / (y1 - y0), 0.0, 1.0)
		var f := lo + (1.0 - lo) * t * t * (3.0 - 2.0 * t)
		var k := c[i]
		c[i] = Color(k.r * f, k.g * f, k.b * f, k.a)
	return self


func offset(p: Vector3):
	for i in range(v.size()):
		v[i] += p
	return self


func build() -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
