class_name MathNoise
extends RefCounted
## Small deterministic noise and smoothing helpers with no engine state.


static func hash01(x: int, y: int, seed_val: int = 0) -> float:
	var h: int = (x * 374761393 + y * 668265263 + seed_val * 1274126177) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	h = h ^ (h >> 16)
	return float(h & 0xffffff) / 16777215.0


static func value2(x: float, y: float, seed_val: int = 0) -> float:
	var ix: int = floori(x)
	var iy: int = floori(y)
	var fx: float = x - float(ix)
	var fy: float = y - float(iy)
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var top: float = lerpf(hash01(ix, iy, seed_val), hash01(ix + 1, iy, seed_val), fx)
	var bottom: float = lerpf(hash01(ix, iy + 1, seed_val), hash01(ix + 1, iy + 1, seed_val), fx)
	return lerpf(top, bottom, fy)


## Fractal value noise in the range 0 to 1.
static func fbm2(x: float, y: float, octaves: int = 4, seed_val: int = 0) -> float:
	var total: float = 0.0
	var amplitude: float = 0.5
	var norm: float = 0.0
	for i: int in octaves:
		total += value2(x, y, seed_val + i * 17) * amplitude
		norm += amplitude
		amplitude *= 0.5
		x *= 2.03
		y *= 2.03
	return total / maxf(norm, 0.0001)


## Frame-rate independent blend weight for lerp and slerp.
static func damp(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)


## Shortest-arc rotation that stays defined when the vectors are opposite.
static func arc(from: Vector3, to: Vector3, fallback_axis: Vector3 = Vector3.RIGHT) -> Quaternion:
	if from.dot(to) < -0.9995:
		var axis: Vector3 = fallback_axis - from * fallback_axis.dot(from)
		if axis.length_squared() < 0.0001:
			axis = from.cross(Vector3.FORWARD if absf(from.z) < 0.9 else Vector3.UP)
		return Quaternion(axis.normalized(), PI)
	return Quaternion(from, to)


## Removes the part of `v` along unit `normal`, normalises, or returns `fallback`.
static func tangent(v: Vector3, normal: Vector3, fallback: Vector3) -> Vector3:
	var flat: Vector3 = v - normal * v.dot(normal)
	return flat.normalized() if flat.length_squared() > 0.00001 else fallback


static func any_tangent(normal: Vector3) -> Vector3:
	var axis: Vector3 = Vector3.FORWARD if absf(normal.z) < 0.9 else Vector3.RIGHT
	return (axis - normal * axis.dot(normal)).normalized()
