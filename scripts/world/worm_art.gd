class_name WormArt
extends Node2D
## Draws the worm along any centre line (the in-game Worm feeds it its path;
## the start screen its own): an eyeless giant sandworm - a smooth, shaded
## tube of leathery hide with a groove and lit ridge at every segment, cracks
## and grit, bolted plates and hooked bone spikes on its back, joints and
## belly and a few random ones, thick most of the way and slimming near the
## tail - whose smaller head, ringed with small spikes, is all maw: circular
## mouths one inside the next, rings of needle teeth turning against each
## other and squeezing in a wave down the throat, spitting dirt.
## `raw`: centre points, head first, SAMPLES_PER_CELL per segment, at least
## (segments + 1) x SAMPLES_PER_CELL + 1 of them.

const W := preload("res://scripts/ui/wasteland.gd")
## Sun-bleached, leathery sandworm hide (dusty ochre-grey, darker than the
## dirt's orange), lit from the upper left: base, groove shadow, ridge
## highlight, outline; the maw's gums and needle teeth.
const SKIN := Color(0.5, 0.43, 0.36)
const SKIN_DARK := Color(0.27, 0.21, 0.17)
const SKIN_LIGHT := Color(0.78, 0.69, 0.56)
const OUTLINE := Color(0.08, 0.06, 0.05)
const MOUTH := Color(0.16, 0.04, 0.04)
const GUM := Color(0.45, 0.16, 0.14)
const TOOTH := Color(0.93, 0.9, 0.82)
## The light comes from here (ridges catch it on this side).
const LIGHT := Vector2(-0.3, -1.0)
## Back armour: bone spikes and bolted, cracked scrap plates.
const SPIKE := Color(0.9, 0.85, 0.72)
const PLATE := Color(0.36, 0.31, 0.28)
const RUST := Color(0.5, 0.25, 0.12)
## Body samples per cell along the path (a smooth tube).
const SAMPLES_PER_CELL := 4
## Cells over which the neck eases from the head's centre onto the path.
const NECK_CELLS := 3
## The drawn head's size against its 5-cell bite.
const HEAD_SCALE := 0.85


## Centre points, head first (SAMPLES_PER_CELL per segment).
var raw: Array[Vector2] = []
## The worm's bite radius (its head is drawn HEAD_SCALE of it).
var bite_radius := 200.0
## Body segments drawn behind the head.
var segments := 24
## Fallback facing when the centre line has no length.
var direction := Vector2.RIGHT
## Seconds, for the pulses, the turning teeth and the spat dirt.
var time := 0.0


func _process(delta: float) -> void:
	time += delta
	queue_redraw()


## Points needed for `segment_count` segments.
static func points_for(segment_count: int) -> int:
	return (segment_count + 1) * SAMPLES_PER_CELL + 1


func _draw() -> void:
	var count := raw.size()
	if count < SAMPLES_PER_CELL * 2:
		return
	var radius := bite_radius
	# Centre line: `raw` samples smoothed so grid turns become bends (the
	# head end stays put), each with a radius (tapering, with a crawling
	# pulse) and a normal toward the light.
	var smooth: Array[Vector2] = []
	for k in count:
		var sum := Vector2.ZERO
		var n := 0
		for j in range(maxi(0, k - 8), mini(count, k + 9)):
			sum += raw[j]
			n += 1
		smooth.append(raw[k].lerp(sum / n, minf(1.0, k / 4.0)))
	# The neck leaves the head from its centre, straight toward where the
	# body goes, and eases onto the path over NECK_CELLS (so the head never
	# sits off the body when it has just turned).
	var neck := mini(count - 1, NECK_CELLS * SAMPLES_PER_CELL)
	var centers: Array[Vector2] = []
	var radii: Array[float] = []
	for k in count:
		if k < neck:
			var f := float(k) / neck
			centers.append(raw[0].lerp(smooth[neck], f).lerp(smooth[k], f * f))
		else:
			centers.append(smooth[k])
		var along := float(k) / (count - 1)
		var pulse := 1.0 + 0.06 * sin(along * 14.0 - time * 5.0)
		radii.append(radius * HEAD_SCALE * lerpf(0.92, 0.45, along * along) * pulse)  # thick most of the way, slim near the tail
	var normals: Array[Vector2] = []
	var tangents: Array[Vector2] = []
	for k in count:
		var ahead := centers[maxi(0, k - 1)]
		var behind := centers[mini(count - 1, k + 1)]
		var tangent := (ahead - behind).normalized() if ahead.distance_to(behind) > 0.01 else direction
		if tangents.size() > 0 and tangent == Vector2.ZERO:
			tangent = tangents[-1]
		tangents.append(tangent)
		var normal := tangent.orthogonal()
		normals.append(normal if normal.dot(LIGHT) >= 0.0 else -normal)
	# The tube: an outline, then the flesh (tail first).
	for k in range(count - 1, -1, -1):
		draw_circle(centers[k], radii[k] + 5.0, OUTLINE)
	for k in range(count - 1, -1, -1):
		draw_circle(centers[k], radii[k], SKIN)
	# Shading strips along the tube: a shadow on the belly side, a highlight
	# and a wet glint on the lit side.
	_strip(centers, radii, normals, -0.98, -0.45, Color(SKIN_DARK, 0.75))
	_strip(centers, radii, normals, -0.45, -0.2, Color(SKIN_DARK, 0.3))
	_strip(centers, radii, normals, 0.25, 0.62, Color(SKIN_LIGHT, 0.45))
	_strip(centers, radii, normals, 0.4, 0.48, Color(1, 0.95, 0.95, 0.35))
	# Hide: at every joint a deep groove with a lit ridge in front of it;
	# on the back of each segment a bolted, cracked scrap plate with a hooked
	# bone spike; cracks and sand grit over the hide.
	for seg in range(segments + 1, 0, -1):
		var k := mini(count - 1, seg * SAMPLES_PER_CELL)
		var c := centers[k]
		var r := radii[k]
		var n := normals[k]
		var t := tangents[k]
		var bow := -t * r * 0.2
		draw_polyline(PackedVector2Array([c + n * r * 0.98, c + bow, c - n * r * 0.98]), SKIN_DARK.darkened(0.3), 8.0)
		var lip := t * 8.0
		draw_polyline(PackedVector2Array([c + n * r * 0.96 + lip, c + bow + lip, c - n * r * 0.96 + lip]), Color(SKIN_LIGHT, 0.55), 4.0)
		# Cracks across the hide between joints.
		for w in 3:
			var kw := mini(count - 1, k - 1 - w)
			var cw := centers[kw]
			var rw := radii[kw]
			var nw := normals[kw]
			var tw := tangents[kw]
			var off := 0.2 + 0.15 * ((w * 7 + seg) % 4)
			var jag := tw * rw * 0.05 * (1.0 if (seg + w) % 2 == 0 else -1.0)
			draw_polyline(PackedVector2Array([cw - nw * rw * 0.95, cw - nw * rw * (0.95 - off) + jag, cw - nw * rw * (0.95 - off * 1.6)]), Color(SKIN_DARK, 0.55), 2.5)
		for g in 6:
			var kg := mini(count - 1, k - (g % SAMPLES_PER_CELL))
			var side := float((seg * 13 + g * 7) % 17) / 8.5 - 1.0
			draw_circle(centers[kg] + normals[kg] * radii[kg] * side * 0.85, 2.5 + (g % 2), Color(SKIN_LIGHT if g % 2 == 0 else SKIN_DARK, 0.5))
		if seg > segments:
			continue
		var mid := mini(count - 1, k + (SAMPLES_PER_CELL >> 1))
		var pc := centers[mid]
		var pr := radii[mid]
		var pn := normals[mid]
		var pt := tangents[mid]
		# Spikes first, so the plate's edge covers their roots: a big hooked
		# one on the back, a smaller one at the joint, and one under the belly.
		_spike(pc + pn * pr * 0.85, pn, -pt, pr * 0.55, pr * 0.15)
		_spike(c + n * r * 0.9, n.rotated(0.35 * (1.0 if n.dot(t.orthogonal()) > 0.0 else -1.0)), -t, r * 0.32, r * 0.09)
		_spike(pc - pn * pr * 0.9, -pn, -pt, pr * 0.3, pr * 0.1)
		# A few random little spikes poking out of the hide (each segment its own).
		for x in 1 + (seg * 7) % 3:
			var hash_x := (seg * 31 + x * 57) % 100
			var ks := mini(count - 1, k + (seg + x * 3) % SAMPLES_PER_CELL)
			var across := float(hash_x) / 100.0 * 1.3 - 0.75
			var out := normals[ks] if across >= 0.0 else -normals[ks]
			var at := centers[ks] + normals[ks] * radii[ks] * across
			_spike(at, out.rotated((float((hash_x * 3) % 7) - 3.0) * 0.12), -tangents[ks], radii[ks] * (0.12 + 0.02 * (hash_x % 4)), radii[ks] * 0.045)
		var plate := PackedVector2Array([pc + pn * pr * 0.42 + pt * pr * 0.3, pc + pn * pr * 0.42 - pt * pr * 0.3,
				pc + pn * pr * 1.0 - pt * pr * 0.24, pc + pn * pr * 1.0 + pt * pr * 0.24])
		draw_colored_polygon(plate, PLATE if seg % 3 != 0 else RUST)
		draw_polyline(PackedVector2Array([plate[0], plate[1], plate[2], plate[3], plate[0]]), OUTLINE, 3.0)
		draw_line(plate[3], plate[0], Color(1, 1, 1, 0.18), 2.0)
		draw_line(plate[0].lerp(plate[3], 0.4), plate[1].lerp(plate[2], 0.6), Color(OUTLINE, 0.6), 2.0)
		for corner in 4:
			draw_circle(plate[corner].lerp(pc + pn * pr * 0.71, 0.22), 3.2, PLATE.lightened(0.45))
	# A blunt, wrinkled tail end.
	var tail := centers[count - 1]
	draw_circle(tail - tangents[count - 1] * radii[count - 1] * 0.5, radii[count - 1] * 0.62, SKIN.darkened(0.1))
	_draw_head(centers[0], tangents[0], normals[0], radius * HEAD_SCALE)


## A hooked bone spike rooted at `root`, pointing along `out`, its tip
## swept toward `back`, `length` long and `half_width` wide at the root.
func _spike(root: Vector2, out: Vector2, back: Vector2, length: float, half_width: float) -> void:
	var side := out.orthogonal() * half_width
	var spike := PackedVector2Array([root + side, root - side, root + out * length + back * length * 0.6])
	draw_colored_polygon(spike, SPIKE)
	draw_polyline(PackedVector2Array([spike[0], spike[2], spike[1]]), OUTLINE, 3.0)
	draw_line(spike[2], spike[2].lerp(root, 0.3), SPIKE.darkened(0.6), 4.0)


## A shading band along the body between `from` and `to` (shares of the
## radius toward the light side; negative: the belly side).
func _strip(centers: Array[Vector2], radii: Array[float], normals: Array[Vector2], from: float, to: float, color: Color) -> void:
	var colors := PackedColorArray([color, color, color, color])
	for k in range(centers.size() - 2, SAMPLES_PER_CELL - 1, -1):
		var a := centers[k + 1]
		var b := centers[k]
		var na := normals[k + 1] * radii[k + 1]
		var nb := normals[k] * radii[k]
		draw_primitive(PackedVector2Array([a + na * from, a + na * to, b + nb * to, b + nb * from]), colors, PackedVector2Array())


## The head: no eyes, all maw. A thick, cracked lip ring; inside, circular
## mouths one inside the next, each a ring of gum bristling with needle
## teeth pointing in toward the black throat, turning against each other
## and squeezing in a wave down the throat. It spits out dirt.
func _draw_head(at: Vector2, forward: Vector2, light: Vector2, radius: float) -> void:
	# Small spikes all round the rim, roots hidden under the head.
	for k in 22:
		var dir := Vector2.from_angle(TAU * k / 22.0 + 0.07)
		var long := 0.16 + 0.06 * float((k * 5) % 3)
		_spike(at + dir * radius * 0.92, dir, Vector2.ZERO, radius * long, radius * 0.05)
	draw_circle(at, radius + 7.0, OUTLINE)
	draw_circle(at, radius, SKIN.lerp(SKIN_DARK, 0.4))
	draw_circle(at + light * radius * 0.06, radius * 0.93, SKIN)
	# The lip: radial ridges all round the rim.
	for k in 40:
		var dir := Vector2.from_angle(TAU * k / 40.0)
		var lit := 0.5 + 0.5 * dir.dot(light.normalized())
		draw_line(at + dir * radius * 0.8, at + dir * radius * 0.97, SKIN_DARK.lerp(SKIN_LIGHT, lit * 0.6), 5.0)
	# The throat, then the mouths, outermost first.
	var throat := radius * 0.78
	draw_circle(at, throat + 5.0, OUTLINE)
	draw_circle(at, throat, MOUTH)
	var rings := 5
	for ring in rings:
		var depth := float(ring) / rings
		var squeeze := 1.0 + 0.06 * sin(time * 4.0 - ring * 1.1)
		var rr := throat * (1.0 - depth * 0.82) * squeeze
		var gum := GUM.darkened(depth * 0.55)
		draw_arc(at, rr, 0.0, TAU, 48, OUTLINE, maxf(5.0, 13.0 - ring * 2.0))
		draw_arc(at, rr, 0.0, TAU, 48, gum, maxf(3.0, 10.0 - ring * 1.8))
		var teeth := 44 - ring * 6
		var spin := time * (0.25 + ring * 0.1) * (1.0 if ring % 2 == 0 else -1.0)
		var reach := rr * (0.5 - depth * 0.12)
		for k in teeth:
			var dir := Vector2.from_angle(TAU * k / teeth + spin)
			var root := at + dir * rr
			var side := dir.orthogonal() * maxf(1.5, 3.5 - ring * 0.4)
			var tip := root - dir * reach * (0.85 + 0.15 * (k % 3)) + dir.orthogonal() * reach * 0.12
			draw_colored_polygon(PackedVector2Array([root + side, root - side, tip]), TOOTH.darkened(depth * 0.65))
	draw_circle(at, throat * 0.1, Color(0, 0, 0))
	# The dirt it spits out.
	for k in 7:
		var life := fposmod(time * 1.3 + k / 7.0, 1.0)
		var spread := forward.rotated((k - 3) * 0.35) * (radius * 0.9 + life * 90.0)
		var chunk := at + spread + Vector2(0, life * life * 160.0)
		var bit := 6.0 + (k % 3) * 3.0
		draw_rect(Rect2(chunk - Vector2(bit, bit) / 2.0, Vector2(bit, bit)), Color(0.45, 0.3, 0.18, 1.0 - life))
