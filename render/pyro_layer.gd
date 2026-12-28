## Soft depth-tested billows, embers and ground residue share the noise volume.
extends "res://render/effect_layer.gd"
enum Shape { BLAST, SMOKE, FLAME, CHAR }


func cloud(
	p: Vector3, width: float, height: float, color: int, strength: float, age: float, seed: float, heat := 1.
):
	stamp(p, right * width, up * height, color, strength, Shape.BLAST, Vector3(age, seed, heat))


func smoke(p: Vector3, width: float, color: int, strength: float, age: float, seed: float, heat := .0):
	stamp(p, right * width, up * width * .89, color, strength, Shape.SMOKE, Vector3(age, seed, heat))


func flame(p: Vector3, width: float, height: float, strength: float, t: float, seed: float):
	# Keep the foot anchored while retaining a silhouette in the top view.
	var lift := (Vector3.UP * .59 + up * .73).normalized()
	stamp(
		p + lift * height * .44,
		right * width,
		lift * height,
		0xff5309,
		strength,
		Shape.FLAME,
		Vector3(t, seed, 1.)
	)


func soot(p: Vector3, r: float, strength: float, age: float, seed: float, heat: float):
	stamp(
		p,
		Vector3.RIGHT * r * 2.,
		Vector3.BACK * r * 2.,
		0x211711,
		strength,
		Shape.CHAR,
		Vector3(age, seed, heat)
	)
