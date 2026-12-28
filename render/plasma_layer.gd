## Along a ribbon local Y is the path, local X is its transverse span.
## All phases come from the battlefield clock so pausing freezes the discharge.
extends "res://render/effect_layer.gd"
enum Shape { ARC, GRID, RAIL, PULSE, FLASH, TRACER, HALO, DISTORTION, ION }


func ribbon(a: Vector3, b: Vector3, width: float, ink: int, strength: float, shape: int, data: Vector3):
	var path := b - a
	var side := eye.cross(path)
	if side.length_squared() < 1e-10 or strength <= .002:
		return
	stamp((a + b) * .5, side.normalized() * width, path, ink, strength, shape, data)


func bolt(
	a: Vector3, b: Vector3, span: float, ink: int, strength: float, time: float, seed: float, size := 1.0
):
	ribbon(a, b, span, ink, strength, Shape.ARC, Vector3(time, seed, size))


func ground(p: Vector3, r: float, ink: int, strength: float, shape: int, data: Vector3):
	stamp(p, Vector3.RIGHT * r * 2, Vector3.BACK * r * 2, ink, strength, shape, data)


func flash(p: Vector3, size: float, ink: int, strength: float, spin := 0.0, aspect := 1.0):
	var x := right * cos(spin) + up * sin(spin)
	var y := up * cos(spin) - right * sin(spin)
	stamp(p, x * size, y * size * aspect, ink, strength, Shape.FLASH)


func hoop(
	p: Vector3, axis: Vector3, r: float, ink: int, strength: float, width: float, phase: float, gaps := 0.0
):
	if r < .005 or strength <= .002:
		return
	var x := axis.cross(Vector3.UP)
	if x.length_squared() < .0001:
		x = Vector3.RIGHT
	x = x.normalized() * 2.2 * r
	var y := x.cross(axis).normalized() * 2.2 * r
	stamp(p, x, y, ink, strength, Shape.HALO, Vector3(width, phase, gaps))
