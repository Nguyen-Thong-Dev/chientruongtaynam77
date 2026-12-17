class_name VectorIconDrawer
extends RefCounted

# Pure geometric 2D vector icon renderer for Chien Truong Tay Nam 77-79.
# Zero Unicode emojis or dingbats -- 100% batched triangle-array CanvasItem geometry.
# Single Vulkan draw call per standalone icon OR per begin_batch()..flush_batch() UI pass.

const SUPPORTED_ICONS: Array = [
	"fire",
	"ads",
	"reload",
	"crouch",
	"vault",
	"frag",
	"smoke",
	"mortar",
	"squad",
	"revive",
	"akm",
	"rpd",
	"b41",
	"m79",
	"k54",
	"order_advance",
	"order_suppress",
	"order_hold",
	"order_smoke",
	"order_breach",
	"pause",
	"settings",
	"star",
	"prone",
	"ping",
	"bandage",
	"fire_mode",
	"fire_mode_semi",
	"layout",
	"stealth",
	"download",
	"trash",
	"check",
	"warning",
	"storage",
	"wifi_off",
	"play",
	"lean_left",
	"lean_right",
	"inspect",
	"graphics",
	"gyro",
	"difficulty",
]

const MIN_STROKE_WIDTH: float = 1.5

# Shared static batch buffers (zero per-primitive draw call splits on Forward Mobile Vulkan/Metal)
static var _batch_active: bool = false
static var _b_pts: PackedVector2Array = PackedVector2Array()
static var _b_cols: PackedColorArray = PackedColorArray()
static var _b_idx: PackedInt32Array = PackedInt32Array()


static func get_supported_icons() -> PackedStringArray:
	return PackedStringArray(SUPPORTED_ICONS)


static func has_icon(icon_name: String) -> bool:
	return SUPPORTED_ICONS.has(icon_name.to_lower())


static func begin_batch() -> void:
	_b_pts.clear()
	_b_cols.clear()
	_b_idx.clear()
	_batch_active = true


static func flush_batch(canvas: CanvasItem) -> void:
	_batch_active = false
	if canvas == null or _b_idx.size() < 3 or _b_pts.is_empty():
		_b_pts.clear()
		_b_cols.clear()
		_b_idx.clear()
		return
	RenderingServer.canvas_item_add_triangle_array(
		canvas.get_canvas_item(),
		_b_idx,
		_b_pts,
		_b_cols
	)
	_b_pts.clear()
	_b_cols.clear()
	_b_idx.clear()


static func draw_icon(
	canvas: CanvasItem,
	icon_name: String,
	center: Vector2,
	size: float,
	color: Color,
	line_width: float = 2.0
) -> void:
	if canvas == null or size <= 0.5:
		return
	var r: float = size * 0.5
	var lw: float = maxf(line_width, MIN_STROKE_WIDTH)
	var key: String = icon_name.to_lower()
	var own_batch: bool = not _batch_active
	if own_batch:
		begin_batch()

	match key:
		"fire":
			_draw_fire(center, r, color, lw)
		"ads":
			_draw_ads(center, r, color, lw)
		"reload":
			_draw_reload(center, r, color, lw)
		"crouch":
			_draw_crouch(center, r, color, lw)
		"vault":
			_draw_vault(center, r, color, lw)
		"frag":
			_draw_frag(center, r, color, lw)
		"smoke":
			_draw_smoke(center, r, color, lw)
		"mortar":
			_draw_mortar(center, r, color, lw)
		"squad":
			_draw_squad(center, r, color, lw)
		"revive":
			_draw_revive(center, r, color, lw)
		"akm":
			_draw_akm(center, r, color, lw)
		"rpd":
			_draw_rpd(center, r, color, lw)
		"b41":
			_draw_b41(center, r, color, lw)
		"m79":
			_draw_m79(center, r, color, lw)
		"k54":
			_draw_k54(center, r, color, lw)
		"order_advance":
			_draw_order_advance(center, r, color)
		"order_suppress":
			_draw_order_suppress(center, r, color, lw)
		"order_hold":
			_draw_order_hold(center, r, color, lw)
		"order_smoke":
			_draw_order_smoke(center, r, color, lw)
		"order_breach":
			_draw_order_breach(center, r, color, lw)
		"pause":
			_draw_pause(center, r, color)
		"settings":
			_draw_settings(center, r, color, lw)
		"star":
			_draw_star(center, r, color)
		"prone":
			_draw_prone(center, r, color, lw)
		"ping":
			_draw_ping(center, r, color, lw)
		"bandage":
			_draw_bandage(center, r, color, lw)
		"fire_mode":
			_draw_fire_mode(center, r, color, lw)
		"fire_mode_semi":
			_draw_fire_mode_semi(center, r, color, lw)
		"layout":
			_draw_layout(center, r, color, lw)
		"stealth":
			_draw_stealth(center, r, color, lw)
		"download":
			_draw_download(center, r, color, lw)
		"trash":
			_draw_trash(center, r, color, lw)
		"check":
			_draw_check(center, r, color, lw)
		"warning":
			_draw_warning(center, r, color, lw)
		"storage":
			_draw_storage(center, r, color, lw)
		"wifi_off":
			_draw_wifi_off(center, r, color, lw)
		"play":
			_draw_play(center, r, color)
		"lean_left":
			_draw_lean_left(center, r, color, lw)
		"lean_right":
			_draw_lean_right(center, r, color, lw)
		"inspect":
			_draw_inspect(center, r, color, lw)
		"graphics":
			_draw_graphics(center, r, color, lw)
		"gyro":
			_draw_gyro(center, r, color, lw)
		"difficulty":
			_draw_difficulty(center, r, color, lw)
		_:
			_draw_fallback_diamond(center, r, color, lw)

	if own_batch:
		flush_batch(canvas)


# ==============================================================================
# BATCHED GEOMETRIC PRIMITIVES (Zero AA draw-call splits, 100% single-batch)
# ==============================================================================

static func batch_circle(c: Vector2, radius: float, color: Color, segments: int = 24) -> void:
	if radius <= 0.25 or color.a <= 0.001:
		return
	var segs: int = clampi(segments, 8, 32)
	var base: int = _b_pts.size()
	_b_pts.append(c)
	_b_cols.append(color)
	var step: float = TAU / float(segs)
	for i in range(segs):
		var a: float = float(i) * step
		_b_pts.append(Vector2(c.x + cos(a) * radius, c.y + sin(a) * radius))
		_b_cols.append(color)
	for i in range(segs):
		var nxt: int = (i + 1) % segs
		_b_idx.append(base)
		_b_idx.append(base + 1 + i)
		_b_idx.append(base + 1 + nxt)


static func batch_arc(
	c: Vector2,
	radius: float,
	start_angle: float,
	end_angle: float,
	segments: int,
	color: Color,
	width: float
) -> void:
	if radius <= 0.25 or color.a <= 0.001:
		return
	var span: float = end_angle - start_angle
	if absf(span) < 0.001:
		return
	var segs: int = clampi(segments, 4, 28)
	var hw: float = maxf(width, MIN_STROKE_WIDTH) * 0.5
	var r_in: float = maxf(radius - hw, 0.0)
	var r_out: float = radius + hw
	var base: int = _b_pts.size()
	for i in range(segs + 1):
		var t: float = float(i) / float(segs)
		var a: float = start_angle + span * t
		var ca: float = cos(a)
		var sa: float = sin(a)
		_b_pts.append(Vector2(c.x + ca * r_in, c.y + sa * r_in))
		_b_cols.append(color)
		_b_pts.append(Vector2(c.x + ca * r_out, c.y + sa * r_out))
		_b_cols.append(color)
	for i in range(segs):
		var v0: int = base + i * 2
		var v1: int = v0 + 1
		var v2: int = v0 + 2
		var v3: int = v0 + 3
		_b_idx.append(v0)
		_b_idx.append(v1)
		_b_idx.append(v3)
		_b_idx.append(v0)
		_b_idx.append(v3)
		_b_idx.append(v2)


static func batch_line(a: Vector2, b: Vector2, color: Color, width: float) -> void:
	if color.a <= 0.001:
		return
	var d: Vector2 = b - a
	var len_sq: float = d.length_squared()
	if len_sq < 0.0001:
		return
	var inv_len: float = 1.0 / sqrt(len_sq)
	var hw: float = maxf(width, MIN_STROKE_WIDTH) * 0.5
	var n: Vector2 = Vector2(-d.y * inv_len * hw, d.x * inv_len * hw)
	var base: int = _b_pts.size()
	_b_pts.append(a - n)
	_b_pts.append(a + n)
	_b_pts.append(b + n)
	_b_pts.append(b - n)
	_b_cols.append(color)
	_b_cols.append(color)
	_b_cols.append(color)
	_b_cols.append(color)
	_b_idx.append(base)
	_b_idx.append(base + 1)
	_b_idx.append(base + 2)
	_b_idx.append(base)
	_b_idx.append(base + 2)
	_b_idx.append(base + 3)


static func batch_polyline(points: PackedVector2Array, color: Color, width: float) -> void:
	var count: int = points.size()
	if count < 2 or color.a <= 0.001:
		return
	var hw: float = maxf(width, MIN_STROKE_WIDTH) * 0.5
	var prev_dir: Vector2 = Vector2.ZERO
	var prev_n: Vector2 = Vector2.ZERO
	var first_dir: Vector2 = Vector2.ZERO
	var first_n: Vector2 = Vector2.ZERO
	var has_prev: bool = false

	for i in range(count - 1):
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var d: Vector2 = b - a
		var len_sq: float = d.length_squared()
		if len_sq < 0.0001:
			continue
		var inv_len: float = 1.0 / sqrt(len_sq)
		var dir: Vector2 = Vector2(d.x * inv_len, d.y * inv_len)
		var n: Vector2 = Vector2(-dir.y * hw, dir.x * hw)

		var base: int = _b_pts.size()
		_b_pts.append(a - n)
		_b_pts.append(a + n)
		_b_pts.append(b + n)
		_b_pts.append(b - n)
		_b_cols.append(color)
		_b_cols.append(color)
		_b_cols.append(color)
		_b_cols.append(color)
		_b_idx.append(base)
		_b_idx.append(base + 1)
		_b_idx.append(base + 2)
		_b_idx.append(base)
		_b_idx.append(base + 2)
		_b_idx.append(base + 3)

		if has_prev:
			_append_bevel_joint(a, prev_dir, prev_n, dir, n, color)
		else:
			first_dir = dir
			first_n = n
			has_prev = true
		prev_dir = dir
		prev_n = n

	if has_prev and count >= 3 and points[0].distance_squared_to(points[count - 1]) < 0.04:
		_append_bevel_joint(points[0], prev_dir, prev_n, first_dir, first_n, color)


static func _append_bevel_joint(
	v: Vector2,
	d0: Vector2,
	n0: Vector2,
	d1: Vector2,
	n1: Vector2,
	color: Color
) -> void:
	var cross: float = d0.x * d1.y - d0.y * d1.x
	if absf(cross) < 0.01:
		return
	var base: int = _b_pts.size()
	_b_pts.append(v)
	if cross > 0.0:
		_b_pts.append(v - n0)
		_b_pts.append(v - n1)
	else:
		_b_pts.append(v + n0)
		_b_pts.append(v + n1)
	_b_cols.append(color)
	_b_cols.append(color)
	_b_cols.append(color)
	_b_idx.append(base)
	_b_idx.append(base + 1)
	_b_idx.append(base + 2)


static func batch_rect_filled(rect: Rect2, color: Color) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0 or color.a <= 0.001:
		return
	var p0: Vector2 = rect.position
	var p1: Vector2 = Vector2(rect.position.x + rect.size.x, rect.position.y)
	var p2: Vector2 = rect.position + rect.size
	var p3: Vector2 = Vector2(rect.position.x, rect.position.y + rect.size.y)
	var base: int = _b_pts.size()
	_b_pts.append(p0)
	_b_pts.append(p1)
	_b_pts.append(p2)
	_b_pts.append(p3)
	_b_cols.append(color)
	_b_cols.append(color)
	_b_cols.append(color)
	_b_cols.append(color)
	_b_idx.append(base)
	_b_idx.append(base + 1)
	_b_idx.append(base + 2)
	_b_idx.append(base)
	_b_idx.append(base + 2)
	_b_idx.append(base + 3)


static func batch_rect_outline(rect: Rect2, color: Color, width: float) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0 or color.a <= 0.001:
		return
	var hw: float = maxf(width, MIN_STROKE_WIDTH) * 0.5
	var x0: float = rect.position.x
	var y0: float = rect.position.y
	var x1: float = x0 + rect.size.x
	var y1: float = y0 + rect.size.y
	var ix0: float = minf(x0 + hw, (x0 + x1) * 0.5)
	var iy0: float = minf(y0 + hw, (y0 + y1) * 0.5)
	var ix1: float = maxf(x1 - hw, (x0 + x1) * 0.5)
	var iy1: float = maxf(y1 - hw, (y0 + y1) * 0.5)
	var ox0: float = x0 - hw
	var oy0: float = y0 - hw
	var ox1: float = x1 + hw
	var oy1: float = y1 + hw

	var base: int = _b_pts.size()
	# Outer ring 0..3, inner ring 4..7
	_b_pts.append(Vector2(ox0, oy0))
	_b_pts.append(Vector2(ox1, oy0))
	_b_pts.append(Vector2(ox1, oy1))
	_b_pts.append(Vector2(ox0, oy1))
	_b_pts.append(Vector2(ix0, iy0))
	_b_pts.append(Vector2(ix1, iy0))
	_b_pts.append(Vector2(ix1, iy1))
	_b_pts.append(Vector2(ix0, iy1))
	for _i in range(8):
		_b_cols.append(color)

	for edge in range(4):
		var o0: int = base + edge
		var o1: int = base + ((edge + 1) % 4)
		var i0: int = base + 4 + edge
		var i1: int = base + 4 + ((edge + 1) % 4)
		_b_idx.append(o0)
		_b_idx.append(o1)
		_b_idx.append(i1)
		_b_idx.append(o0)
		_b_idx.append(i1)
		_b_idx.append(i0)


static func batch_polygon(points: PackedVector2Array, color: Color) -> void:
	if points.size() < 3 or color.a <= 0.001:
		return
	var tris: PackedInt32Array = Geometry2D.triangulate_polygon(points)
	if tris.size() < 3:
		return
	var base: int = _b_pts.size()
	for i in range(points.size()):
		_b_pts.append(points[i])
		_b_cols.append(color)
	for i in range(tris.size()):
		_b_idx.append(base + tris[i])


static func batch_pill(
	rect: Rect2,
	fill_col: Color,
	border_col: Color,
	border_w: float,
	segments: int = 8
) -> void:
	var rad: float = minf(rect.size.y * 0.5, rect.size.x * 0.5)
	var left_c: Vector2 = Vector2(rect.position.x + rad, rect.position.y + rad)
	var right_c: Vector2 = Vector2(rect.position.x + rect.size.x - rad, rect.position.y + rad)
	var segs: int = clampi(segments, 4, 14)
	var ring: PackedVector2Array = PackedVector2Array()
	for i in range(segs + 1):
		var a: float = PI * 0.5 + float(i) * PI / float(segs)
		ring.append(left_c + Vector2(cos(a), sin(a)) * rad)
	for i in range(segs + 1):
		var a: float = -PI * 0.5 + float(i) * PI / float(segs)
		ring.append(right_c + Vector2(cos(a), sin(a)) * rad)

	# Convex pill fill via direct triangle fan (no earcut needed)
	var count: int = ring.size()
	if count >= 3 and fill_col.a > 0.001:
		var center: Vector2 = rect.get_center()
		var base: int = _b_pts.size()
		_b_pts.append(center)
		_b_cols.append(fill_col)
		for i in range(count):
			_b_pts.append(ring[i])
			_b_cols.append(fill_col)
		for i in range(count):
			_b_idx.append(base)
			_b_idx.append(base + 1 + i)
			_b_idx.append(base + 1 + ((i + 1) % count))

	# Closed crisp border outline
	var outline: PackedVector2Array = ring.duplicate()
	outline.append(ring[0])
	batch_polyline(outline, border_col, border_w)


static func _pt(center: Vector2, r: float, x: float, y: float) -> Vector2:
	return Vector2(center.x + x * r, center.y + y * r)


static func _pts(center: Vector2, r: float, coords: Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	out.resize(coords.size())
	for i in range(coords.size()):
		var v: Vector2 = coords[i]
		out[i] = Vector2(center.x + v.x * r, center.y + v.y * r)
	return out


static func _draw_arrowhead(
	tip: Vector2,
	dir: Vector2,
	length: float,
	half_width: float,
	color: Color
) -> void:
	var d: Vector2 = dir.normalized()
	if d.length_squared() < 0.0001:
		return
	var perp: Vector2 = Vector2(-d.y, d.x)
	var base_p: Vector2 = tip - d * length
	var base: int = _b_pts.size()
	_b_pts.append(tip)
	_b_pts.append(base_p + perp * half_width)
	_b_pts.append(base_p - perp * half_width)
	_b_cols.append(color)
	_b_cols.append(color)
	_b_cols.append(color)
	_b_idx.append(base)
	_b_idx.append(base + 1)
	_b_idx.append(base + 2)


# ==============================================================================
# 23 TACTICAL VECTOR ICONS (Identical Visual Design, 100% Single-Batch)
# ==============================================================================

# 1. FIRE: Crisp rifle cartridge + muzzle starburst reticle
static func _draw_fire(c: Vector2, r: float, col: Color, lw: float) -> void:
	var soft: Color = Color(col.r, col.g, col.b, col.a * 0.55)
	batch_arc(c, r * 0.90, -PI * 0.85, -PI * 0.52, 8, soft, maxf(lw * 0.85, MIN_STROKE_WIDTH))
	batch_arc(c, r * 0.90, PI * 0.15, PI * 0.48, 8, soft, maxf(lw * 0.85, MIN_STROKE_WIDTH))

	var angle: float = -PI * 0.25
	var fwd: Vector2 = Vector2(cos(angle), sin(angle))
	var right: Vector2 = Vector2(-fwd.y, fwd.x)

	var bullet_poly: PackedVector2Array = PackedVector2Array([
		c + fwd * (r * 0.44),
		c + fwd * (r * 0.16) + right * (r * 0.19),
		c - fwd * (r * 0.54) + right * (r * 0.19),
		c - fwd * (r * 0.54) - right * (r * 0.19),
		c + fwd * (r * 0.16) - right * (r * 0.19),
	])
	batch_polygon(bullet_poly, col)

	var rim_a: Vector2 = c - fwd * (r * 0.66) - right * (r * 0.21)
	var rim_b: Vector2 = c - fwd * (r * 0.66) + right * (r * 0.21)
	batch_line(rim_a, rim_b, col, maxf(lw * 1.35, r * 0.11))

	var flash_origin: Vector2 = c + fwd * (r * 0.54)
	var ray_angles: Array[float] = [
		angle,
		angle - 0.56,
		angle + 0.56,
		angle - 1.15,
		angle + 1.15,
	]
	var ray_lengths: Array[float] = [0.42, 0.34, 0.34, 0.26, 0.26]
	for i in range(ray_angles.size()):
		var ra: float = ray_angles[i]
		var rl: float = ray_lengths[i] * r
		var rv: Vector2 = Vector2(cos(ra), sin(ra))
		batch_line(flash_origin + rv * (r * 0.04), flash_origin + rv * rl, col, lw * 1.1)


# 2. ADS: Iron-sight / precision crosshair ring + center dot
static func _draw_ads(c: Vector2, r: float, col: Color, lw: float) -> void:
	batch_arc(c, r * 0.72, 0.0, TAU, 24, col, lw * 1.05)
	batch_line(_pt(c, r, 0.0, -0.98), _pt(c, r, 0.0, -0.34), col, lw * 1.1)
	batch_line(_pt(c, r, 0.0, 0.34), _pt(c, r, 0.0, 0.98), col, lw * 1.1)
	batch_line(_pt(c, r, -0.98, 0.0), _pt(c, r, -0.34, 0.0), col, lw * 1.1)
	batch_line(_pt(c, r, 0.34, 0.0), _pt(c, r, 0.98, 0.0), col, lw * 1.1)
	var tick_col: Color = Color(col.r, col.g, col.b, col.a * 0.7)
	batch_line(_pt(c, r, -0.52, -0.10), _pt(c, r, -0.52, 0.10), tick_col, maxf(lw * 0.85, MIN_STROKE_WIDTH))
	batch_line(_pt(c, r, 0.52, -0.10), _pt(c, r, 0.52, 0.10), tick_col, maxf(lw * 0.85, MIN_STROKE_WIDTH))
	batch_circle(c, maxf(r * 0.12, 2.0), col, 12)


# 3. RELOAD: Curved dual circular arrows
static func _draw_reload(c: Vector2, r: float, col: Color, lw: float) -> void:
	var arc_r: float = r * 0.68
	var stroke: float = lw * 1.15
	var a1_start: float = deg_to_rad(-150.0)
	var a1_end: float = deg_to_rad(-22.0)
	batch_arc(c, arc_r, a1_start, a1_end, 14, col, stroke)
	var tip1: Vector2 = c + Vector2(cos(a1_end), sin(a1_end)) * arc_r
	var dir1: Vector2 = Vector2(-sin(a1_end), cos(a1_end))
	_draw_arrowhead(tip1 + dir1 * (r * 0.12), dir1, r * 0.30, r * 0.21, col)

	var a2_start: float = deg_to_rad(30.0)
	var a2_end: float = deg_to_rad(158.0)
	batch_arc(c, arc_r, a2_start, a2_end, 14, col, stroke)
	var tip2: Vector2 = c + Vector2(cos(a2_end), sin(a2_end)) * arc_r
	var dir2: Vector2 = Vector2(-sin(a2_end), cos(a2_end))
	_draw_arrowhead(tip2 + dir2 * (r * 0.12), dir2, r * 0.30, r * 0.21, col)


# 4. CROUCH: Soldier crouch/slide silhouette + downward tactical chevron
static func _draw_crouch(c: Vector2, r: float, col: Color, lw: float) -> void:
	var limb_w: float = maxf(lw * 1.45, r * 0.17)
	batch_circle(_pt(c, r, -0.08, -0.44), r * 0.18, col, 14)
	var body_line: PackedVector2Array = _pts(c, r, [
		Vector2(-0.14, -0.22),
		Vector2(-0.28, 0.16),
		Vector2(0.24, 0.18),
		Vector2(0.32, 0.64),
	])
	batch_polyline(body_line, col, limb_w)
	batch_line(_pt(c, r, -0.28, 0.16), _pt(c, r, -0.52, 0.62), col, limb_w * 0.92)
	batch_line(_pt(c, r, -0.14, -0.12), _pt(c, r, 0.42, -0.06), col, lw * 1.15)
	var ground_col: Color = Color(col.r, col.g, col.b, col.a * 0.6)
	batch_line(_pt(c, r, -0.78, 0.74), _pt(c, r, 0.78, 0.74), ground_col, maxf(lw * 0.95, MIN_STROKE_WIDTH))
	var chev: PackedVector2Array = _pts(c, r, [
		Vector2(0.26, -0.66),
		Vector2(0.52, -0.40),
		Vector2(0.78, -0.66),
	])
	batch_polyline(chev, col, lw * 1.15)


# 5. VAULT: Upward double vault chevron over horizontal cover bar
static func _draw_vault(c: Vector2, r: float, col: Color, lw: float) -> void:
	var bar_rect: Rect2 = Rect2(
		c.x - r * 0.82,
		c.y + r * 0.28,
		r * 1.64,
		r * 0.28
	)
	batch_rect_filled(bar_rect, col)
	batch_line(_pt(c, r, -0.68, 0.56), _pt(c, r, -0.68, 0.76), col, lw * 1.1)
	batch_line(_pt(c, r, 0.68, 0.56), _pt(c, r, 0.68, 0.76), col, lw * 1.1)

	var top_chev: PackedVector2Array = _pts(c, r, [
		Vector2(-0.56, -0.22),
		Vector2(0.0, -0.78),
		Vector2(0.56, -0.22),
	])
	batch_polyline(top_chev, col, maxf(lw * 1.35, r * 0.14))

	var low_chev: PackedVector2Array = _pts(c, r, [
		Vector2(-0.42, 0.12),
		Vector2(0.0, -0.30),
		Vector2(0.42, 0.12),
	])
	batch_polyline(low_chev, Color(col.r, col.g, col.b, col.a * 0.78), lw * 1.1)


# 6. FRAG: Classic F1 grenade silhouette with safety spoon and pull-pin ring
static func _draw_frag(c: Vector2, r: float, col: Color, lw: float) -> void:
	var body: PackedVector2Array = _pts(c, r, [
		Vector2(-0.24, -0.34),
		Vector2(0.24, -0.34),
		Vector2(0.48, -0.06),
		Vector2(0.48, 0.42),
		Vector2(0.24, 0.78),
		Vector2(-0.24, 0.78),
		Vector2(-0.48, 0.42),
		Vector2(-0.48, -0.06),
	])
	batch_polygon(body, col)

	var fuse: Rect2 = Rect2(c.x - r * 0.18, c.y - r * 0.64, r * 0.36, r * 0.30)
	batch_rect_filled(fuse, col)

	var spoon: PackedVector2Array = _pts(c, r, [
		Vector2(0.06, -0.62),
		Vector2(0.54, -0.52),
		Vector2(0.70, -0.08),
		Vector2(0.68, 0.34),
	])
	batch_polyline(spoon, col, lw * 1.15)

	batch_arc(_pt(c, r, -0.44, -0.56), r * 0.20, 0.0, TAU, 14, col, lw * 1.05)
	batch_line(_pt(c, r, -0.26, -0.54), _pt(c, r, -0.14, -0.54), col, lw)

	var groove: Color = Color(0.06, 0.08, 0.08, 0.55)
	var gw: float = maxf(lw * 0.75, MIN_STROKE_WIDTH)
	batch_line(_pt(c, r, -0.42, 0.04), _pt(c, r, 0.42, 0.04), groove, gw)
	batch_line(_pt(c, r, -0.42, 0.36), _pt(c, r, 0.42, 0.36), groove, gw)
	batch_line(_pt(c, r, 0.0, -0.28), _pt(c, r, 0.0, 0.72), groove, gw)


# 7. SMOKE: Canister cylinder with curling smoke wave lines
static func _draw_smoke(c: Vector2, r: float, col: Color, lw: float) -> void:
	var body_rect: Rect2 = Rect2(c.x - r * 0.62, c.y - r * 0.06, r * 0.56, r * 0.84)
	batch_rect_filled(body_rect, col)
	var cap_rect: Rect2 = Rect2(c.x - r * 0.54, c.y - r * 0.22, r * 0.40, r * 0.14)
	batch_rect_filled(cap_rect, col)
	var band: Color = Color(0.07, 0.09, 0.10, 0.55)
	var bw: float = maxf(lw * 0.85, MIN_STROKE_WIDTH)
	batch_line(_pt(c, r, -0.60, 0.22), _pt(c, r, -0.08, 0.22), band, bw)
	batch_line(_pt(c, r, -0.60, 0.52), _pt(c, r, -0.08, 0.52), band, bw)

	var wave1: PackedVector2Array = _pts(c, r, [
		Vector2(-0.32, -0.32),
		Vector2(-0.14, -0.58),
		Vector2(0.16, -0.50),
		Vector2(0.46, -0.78),
		Vector2(0.76, -0.66),
	])
	batch_polyline(wave1, col, lw * 1.15)

	var wave2: PackedVector2Array = _pts(c, r, [
		Vector2(-0.04, -0.24),
		Vector2(0.20, -0.34),
		Vector2(0.42, -0.18),
		Vector2(0.74, -0.32),
	])
	batch_polyline(wave2, Color(col.r, col.g, col.b, col.a * 0.85), lw * 1.05)

	var wave3: PackedVector2Array = _pts(c, r, [
		Vector2(0.10, 0.08),
		Vector2(0.36, 0.00),
		Vector2(0.56, 0.14),
		Vector2(0.82, 0.04),
	])
	batch_polyline(wave3, Color(col.r, col.g, col.b, col.a * 0.68), maxf(lw * 0.95, MIN_STROKE_WIDTH))


# 8. MORTAR: Dual binocular lenses + parabolic artillery arc + impact reticle
static func _draw_mortar(c: Vector2, r: float, col: Color, lw: float) -> void:
	var left_eye: Vector2 = _pt(c, r, -0.40, 0.42)
	var right_eye: Vector2 = _pt(c, r, 0.40, 0.42)
	var eye_r: float = r * 0.30
	batch_arc(left_eye, eye_r, 0.0, TAU, 18, col, lw * 1.15)
	batch_arc(right_eye, eye_r, 0.0, TAU, 18, col, lw * 1.15)
	var glint: Color = Color(col.r, col.g, col.b, col.a * 0.55)
	batch_arc(left_eye, eye_r * 0.56, -PI * 0.8, -PI * 0.25, 8, glint, maxf(lw * 0.85, MIN_STROKE_WIDTH))
	batch_arc(right_eye, eye_r * 0.56, -PI * 0.8, -PI * 0.25, 8, glint, maxf(lw * 0.85, MIN_STROKE_WIDTH))
	batch_line(_pt(c, r, -0.11, 0.36), _pt(c, r, 0.11, 0.36), col, lw * 1.25)
	batch_line(_pt(c, r, -0.11, 0.48), _pt(c, r, 0.11, 0.48), col, lw)

	var arc_pts: PackedVector2Array = PackedVector2Array()
	var steps: int = 10
	arc_pts.resize(steps + 1)
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var x: float = lerpf(-0.68, 0.64, t)
		var y: float = -0.16 - 4.0 * 0.62 * t * (1.0 - t)
		arc_pts[i] = _pt(c, r, x, y)
	batch_polyline(arc_pts, col, lw * 1.1)
	var end_p: Vector2 = arc_pts[steps]
	var prev_p: Vector2 = arc_pts[steps - 1]
	_draw_arrowhead(end_p, end_p - prev_p, r * 0.24, r * 0.16, col)
	batch_circle(_pt(c, r, 0.70, -0.08), maxf(r * 0.08, 1.8), col, 10)


# 9. SQUAD: 3 tactical formation chevrons inside squad diamond
static func _draw_squad(c: Vector2, r: float, col: Color, lw: float) -> void:
	var frame: PackedVector2Array = _pts(c, r, [
		Vector2(0.0, -0.92),
		Vector2(0.92, 0.0),
		Vector2(0.0, 0.92),
		Vector2(-0.92, 0.0),
		Vector2(0.0, -0.92),
	])
	batch_polyline(frame, Color(col.r, col.g, col.b, col.a * 0.45), maxf(lw * 0.85, MIN_STROKE_WIDTH))

	var lead: PackedVector2Array = _pts(c, r, [
		Vector2(-0.34, -0.18),
		Vector2(0.0, -0.56),
		Vector2(0.34, -0.18),
	])
	batch_polyline(lead, col, maxf(lw * 1.35, r * 0.14))

	var left_w: PackedVector2Array = _pts(c, r, [
		Vector2(-0.64, 0.42),
		Vector2(-0.36, 0.12),
		Vector2(-0.08, 0.42),
	])
	batch_polyline(left_w, col, lw * 1.15)

	var right_w: PackedVector2Array = _pts(c, r, [
		Vector2(0.08, 0.42),
		Vector2(0.36, 0.12),
		Vector2(0.64, 0.42),
	])
	batch_polyline(right_w, col, lw * 1.15)


# 10. REVIVE: Bold military medic cross inside tactical ring
static func _draw_revive(c: Vector2, r: float, col: Color, lw: float) -> void:
	batch_arc(c, r * 0.86, 0.0, TAU, 24, col, lw * 1.15)
	var arm_len: float = r * 0.54
	var arm_half_w: float = r * 0.17
	var v_bar: Rect2 = Rect2(c.x - arm_half_w, c.y - arm_len, arm_half_w * 2.0, arm_len * 2.0)
	var h_bar: Rect2 = Rect2(c.x - arm_len, c.y - arm_half_w, arm_len * 2.0, arm_half_w * 2.0)
	batch_rect_filled(v_bar, col)
	batch_rect_filled(h_bar, col)


# 11. AKM: Side-profile AK rifle + iconic curved banana magazine silhouette
static func _draw_akm(c: Vector2, r: float, col: Color, lw: float) -> void:
	var body: PackedVector2Array = _pts(c, r, [
		Vector2(-0.92, -0.02),
		Vector2(-0.92, 0.24),
		Vector2(-0.52, 0.12),
		Vector2(0.18, 0.12),
		Vector2(0.54, 0.04),
		Vector2(0.54, -0.14),
		Vector2(0.14, -0.16),
		Vector2(0.10, -0.22),
		Vector2(-0.48, -0.20),
		Vector2(-0.54, -0.10),
	])
	batch_polygon(body, col)

	var grip: PackedVector2Array = _pts(c, r, [
		Vector2(-0.42, 0.10),
		Vector2(-0.26, 0.10),
		Vector2(-0.34, 0.48),
		Vector2(-0.50, 0.46),
	])
	batch_polygon(grip, col)

	var mag: PackedVector2Array = _pts(c, r, [
		Vector2(-0.08, 0.10),
		Vector2(0.10, 0.10),
		Vector2(0.22, 0.42),
		Vector2(0.32, 0.56),
		Vector2(0.14, 0.62),
		Vector2(0.02, 0.42),
	])
	batch_polygon(mag, col)

	batch_line(_pt(c, r, 0.50, -0.03), _pt(c, r, 0.94, -0.03), col, maxf(lw * 1.15, r * 0.09))
	batch_line(_pt(c, r, 0.52, -0.12), _pt(c, r, 0.64, -0.03), col, maxf(lw * 0.9, MIN_STROKE_WIDTH))
	batch_line(_pt(c, r, 0.84, -0.03), _pt(c, r, 0.84, -0.22), col, maxf(lw * 0.95, MIN_STROKE_WIDTH))


# 12. RPD: Side-profile LMG + signature circular drum magazine + bipod
static func _draw_rpd(c: Vector2, r: float, col: Color, lw: float) -> void:
	var body: PackedVector2Array = _pts(c, r, [
		Vector2(-0.92, -0.04),
		Vector2(-0.92, 0.24),
		Vector2(-0.50, 0.10),
		Vector2(0.22, 0.10),
		Vector2(0.56, 0.02),
		Vector2(0.56, -0.14),
		Vector2(0.18, -0.18),
		Vector2(-0.48, -0.18),
		Vector2(-0.54, -0.10),
	])
	batch_polygon(body, col)

	var grip: PackedVector2Array = _pts(c, r, [
		Vector2(-0.42, 0.08),
		Vector2(-0.26, 0.08),
		Vector2(-0.34, 0.44),
		Vector2(-0.48, 0.42),
	])
	batch_polygon(grip, col)

	batch_circle(_pt(c, r, 0.04, 0.34), r * 0.25, col, 16)
	batch_arc(_pt(c, r, 0.04, 0.34), r * 0.13, 0.0, TAU, 14, Color(0.06, 0.08, 0.08, 0.55), maxf(lw * 0.85, MIN_STROKE_WIDTH))

	batch_line(_pt(c, r, 0.52, -0.05), _pt(c, r, 0.94, -0.05), col, maxf(lw * 1.25, r * 0.10))
	batch_line(_pt(c, r, 0.86, -0.05), _pt(c, r, 0.86, -0.24), col, maxf(lw * 0.95, MIN_STROKE_WIDTH))
	batch_line(_pt(c, r, 0.68, -0.02), _pt(c, r, 0.54, 0.42), col, lw)
	batch_line(_pt(c, r, 0.68, -0.02), _pt(c, r, 0.82, 0.42), col, lw)


# 13. B41: Side-profile RPG-7 launch tube + flared rear exhaust + bulbous warhead
static func _draw_b41(c: Vector2, r: float, col: Color, lw: float) -> void:
	var cone: PackedVector2Array = _pts(c, r, [
		Vector2(-0.94, -0.18),
		Vector2(-0.74, -0.08),
		Vector2(-0.74, 0.08),
		Vector2(-0.94, 0.18),
	])
	batch_polygon(cone, col)

	var tube: PackedVector2Array = _pts(c, r, [
		Vector2(-0.76, -0.08),
		Vector2(-0.34, -0.08),
		Vector2(-0.24, -0.14),
		Vector2(0.18, -0.14),
		Vector2(0.28, -0.08),
		Vector2(0.46, -0.08),
		Vector2(0.46, 0.08),
		Vector2(0.28, 0.08),
		Vector2(0.18, 0.14),
		Vector2(-0.24, 0.14),
		Vector2(-0.34, 0.08),
		Vector2(-0.76, 0.08),
	])
	batch_polygon(tube, col)

	var warhead: PackedVector2Array = _pts(c, r, [
		Vector2(0.44, -0.07),
		Vector2(0.64, -0.26),
		Vector2(0.95, 0.0),
		Vector2(0.64, 0.26),
		Vector2(0.44, 0.07),
	])
	batch_polygon(warhead, col)

	var grip_rear: PackedVector2Array = _pts(c, r, [
		Vector2(-0.30, 0.10),
		Vector2(-0.18, 0.10),
		Vector2(-0.24, 0.40),
		Vector2(-0.36, 0.38),
	])
	var grip_front: PackedVector2Array = _pts(c, r, [
		Vector2(0.08, 0.10),
		Vector2(0.20, 0.10),
		Vector2(0.16, 0.38),
		Vector2(0.04, 0.38),
	])
	batch_polygon(grip_rear, col)
	batch_polygon(grip_front, col)
	batch_line(_pt(c, r, -0.04, -0.14), _pt(c, r, -0.04, -0.32), col, lw * 1.05)
	batch_line(_pt(c, r, -0.12, -0.30), _pt(c, r, 0.08, -0.30), col, lw * 1.05)


# 14. M79: Stubby break-action 40mm grenade launcher silhouette
static func _draw_m79(c: Vector2, r: float, col: Color, lw: float) -> void:
	var body: PackedVector2Array = _pts(c, r, [
		Vector2(-0.88, 0.06),
		Vector2(-0.88, 0.40),
		Vector2(-0.34, 0.16),
		Vector2(-0.16, 0.16),
		Vector2(-0.04, 0.12),
		Vector2(0.40, 0.12),
		Vector2(0.46, 0.04),
		Vector2(0.76, 0.04),
		Vector2(0.76, -0.16),
		Vector2(-0.18, -0.16),
		Vector2(-0.34, -0.06),
	])
	batch_polygon(body, col)

	var guard: PackedVector2Array = _pts(c, r, [
		Vector2(-0.28, 0.14),
		Vector2(-0.22, 0.32),
		Vector2(-0.04, 0.32),
		Vector2(0.00, 0.12),
	])
	batch_polyline(guard, col, maxf(lw * 0.95, MIN_STROKE_WIDTH))

	batch_rect_outline(Rect2(c.x + r * 0.18, c.y - r * 0.44, r * 0.16, r * 0.28), col, maxf(lw * 0.95, MIN_STROKE_WIDTH))
	batch_line(_pt(c, r, 0.18, -0.30), _pt(c, r, 0.34, -0.30), col, maxf(lw * 0.85, MIN_STROKE_WIDTH))


# 15. K54: Side-profile Tokarev K54 service pistol silhouette
static func _draw_k54(c: Vector2, r: float, col: Color, lw: float) -> void:
	var pistol: PackedVector2Array = _pts(c, r, [
		Vector2(-0.62, -0.40),
		Vector2(0.68, -0.40),
		Vector2(0.68, -0.10),
		Vector2(-0.06, -0.10),
		Vector2(-0.16, 0.06),
		Vector2(-0.28, 0.66),
		Vector2(-0.64, 0.62),
		Vector2(-0.48, -0.08),
		Vector2(-0.62, -0.18),
	])
	batch_polygon(pistol, col)

	batch_line(_pt(c, r, 0.60, -0.40), _pt(c, r, 0.60, -0.50), col, maxf(lw * 0.95, MIN_STROKE_WIDTH))
	batch_line(_pt(c, r, -0.62, -0.36), _pt(c, r, -0.72, -0.46), col, lw)

	var guard: PackedVector2Array = _pts(c, r, [
		Vector2(-0.16, -0.10),
		Vector2(-0.14, 0.22),
		Vector2(0.18, 0.22),
		Vector2(0.22, -0.10),
	])
	batch_polyline(guard, col, lw)
	batch_line(_pt(c, r, 0.02, -0.08), _pt(c, r, -0.04, 0.14), col, maxf(lw * 0.9, MIN_STROKE_WIDTH))


# 16. ORDER_ADVANCE: Double bold forward/upward assault chevrons
static func _draw_order_advance(c: Vector2, r: float, col: Color) -> void:
	var upper: PackedVector2Array = _pts(c, r, [
		Vector2(0.0, -0.84),
		Vector2(0.74, -0.12),
		Vector2(0.50, 0.08),
		Vector2(0.0, -0.42),
		Vector2(-0.50, 0.08),
		Vector2(-0.74, -0.12),
	])
	var lower: PackedVector2Array = _pts(c, r, [
		Vector2(0.0, -0.12),
		Vector2(0.74, 0.60),
		Vector2(0.50, 0.80),
		Vector2(0.0, 0.30),
		Vector2(-0.50, 0.80),
		Vector2(-0.74, 0.60),
	])
	batch_polygon(upper, col)
	batch_polygon(lower, Color(col.r, col.g, col.b, col.a * 0.82))


# 17. ORDER_SUPPRESS: 3 parallel horizontal burst arrows
static func _draw_order_suppress(c: Vector2, r: float, col: Color, lw: float) -> void:
	var rows: Array[float] = [-0.48, 0.0, 0.48]
	var tips: Array[float] = [0.76, 0.92, 0.76]
	var starts: Array[float] = [-0.82, -0.66, -0.82]
	for i in range(3):
		var y: float = rows[i]
		var a: Vector2 = _pt(c, r, starts[i], y)
		var b: Vector2 = _pt(c, r, tips[i] - 0.16, y)
		batch_line(a, b, col, maxf(lw * 1.15, r * 0.10))
		_draw_arrowhead(_pt(c, r, tips[i], y), Vector2.RIGHT, r * 0.28, r * 0.16, col)


# 18. ORDER_HOLD: Fortified shield outline + inner reinforcement bar
static func _draw_order_hold(c: Vector2, r: float, col: Color, lw: float) -> void:
	var shield: PackedVector2Array = _pts(c, r, [
		Vector2(0.0, -0.86),
		Vector2(0.72, -0.58),
		Vector2(0.68, 0.14),
		Vector2(0.38, 0.58),
		Vector2(0.0, 0.88),
		Vector2(-0.38, 0.58),
		Vector2(-0.68, 0.14),
		Vector2(-0.72, -0.58),
		Vector2(0.0, -0.86),
	])
	batch_polyline(shield, col, maxf(lw * 1.25, r * 0.12))
	batch_line(_pt(c, r, 0.0, -0.44), _pt(c, r, 0.0, 0.42), col, lw * 1.1)
	batch_line(_pt(c, r, -0.36, -0.10), _pt(c, r, 0.36, -0.10), col, lw * 1.1)


# 19. ORDER_SMOKE: Billowing smoke cloud contour
static func _draw_order_smoke(c: Vector2, r: float, col: Color, lw: float) -> void:
	var stroke: float = maxf(lw * 1.15, r * 0.10)
	batch_arc(_pt(c, r, -0.42, 0.14), r * 0.34, PI * 0.5, PI * 1.55, 12, col, stroke)
	batch_arc(_pt(c, r, -0.12, -0.22), r * 0.42, PI * 1.05, PI * 1.92, 12, col, stroke)
	batch_arc(_pt(c, r, 0.38, 0.08), r * 0.36, -PI * 0.48, PI * 0.5, 12, col, stroke)
	batch_line(_pt(c, r, -0.42, 0.48), _pt(c, r, 0.38, 0.48), col, stroke)
	var curl: Color = Color(col.r, col.g, col.b, col.a * 0.65)
	batch_arc(_pt(c, r, -0.06, 0.06), r * 0.20, PI * 1.1, PI * 1.85, 8, curl, maxf(lw * 0.9, MIN_STROKE_WIDTH))
	batch_line(_pt(c, r, -0.58, 0.72), _pt(c, r, 0.58, 0.72), curl, maxf(lw * 0.9, MIN_STROKE_WIDTH))


# 20. ORDER_BREACH: Explosion starburst shattering vertical wall line
static func _draw_order_breach(c: Vector2, r: float, col: Color, lw: float) -> void:
	var wall_top: Rect2 = Rect2(c.x - r * 0.42, c.y - r * 0.88, r * 0.24, r * 0.44)
	var wall_bot: Rect2 = Rect2(c.x - r * 0.42, c.y + r * 0.44, r * 0.24, r * 0.44)
	batch_rect_filled(wall_top, Color(col.r, col.g, col.b, col.a * 0.78))
	batch_rect_filled(wall_bot, Color(col.r, col.g, col.b, col.a * 0.78))

	var burst_center: Vector2 = _pt(c, r, -0.06, 0.0)
	var burst_pts: PackedVector2Array = PackedVector2Array()
	var spikes: int = 8
	burst_pts.resize(spikes * 2)
	for i in range(spikes * 2):
		var ang: float = float(i) * PI / float(spikes) - PI * 0.5
		var rad: float = (r * 0.54) if (i % 2 == 0) else (r * 0.22)
		burst_pts[i] = burst_center + Vector2(cos(ang), sin(ang)) * rad
	batch_polygon(burst_pts, col)

	var shard1: PackedVector2Array = _pts(c, r, [
		Vector2(0.56, -0.54),
		Vector2(0.84, -0.44),
		Vector2(0.64, -0.26),
	])
	var shard2: PackedVector2Array = _pts(c, r, [
		Vector2(0.60, 0.28),
		Vector2(0.88, 0.46),
		Vector2(0.58, 0.56),
	])
	batch_polygon(shard1, col)
	batch_polygon(shard2, col)
	batch_line(_pt(c, r, 0.48, 0.0), _pt(c, r, 0.90, 0.0), col, lw)


# 21. PAUSE: Two crisp vertical bars
static func _draw_pause(c: Vector2, r: float, col: Color) -> void:
	var bar_w: float = r * 0.34
	var bar_h: float = r * 1.36
	var left_bar: Rect2 = Rect2(c.x - r * 0.54, c.y - bar_h * 0.5, bar_w, bar_h)
	var right_bar: Rect2 = Rect2(c.x + r * 0.20, c.y - bar_h * 0.5, bar_w, bar_h)
	batch_rect_filled(left_bar, col)
	batch_rect_filled(right_bar, col)


# 22. SETTINGS: 8-tooth precision gear ring + hollow center bore
static func _draw_settings(c: Vector2, r: float, col: Color, lw: float) -> void:
	var teeth: int = 8
	var outer_r: float = r * 0.88
	var base_r: float = r * 0.64
	var tooth_half: float = TAU / float(teeth) * 0.22
	var step: float = TAU / float(teeth)
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(teeth):
		var a: float = float(i) * step
		pts.append(c + Vector2(cos(a - tooth_half * 1.25), sin(a - tooth_half * 1.25)) * base_r)
		pts.append(c + Vector2(cos(a - tooth_half), sin(a - tooth_half)) * outer_r)
		pts.append(c + Vector2(cos(a + tooth_half), sin(a + tooth_half)) * outer_r)
		pts.append(c + Vector2(cos(a + tooth_half * 1.25), sin(a + tooth_half * 1.25)) * base_r)
	pts.append(pts[0])
	batch_polyline(pts, col, maxf(lw * 1.05, r * 0.11))
	batch_arc(c, r * 0.34, 0.0, TAU, 18, col, maxf(lw * 1.15, r * 0.12))


# 23. STAR: 5-point military star polygon (exact golden-ratio inner radius)
static func _draw_star(c: Vector2, r: float, col: Color) -> void:
	var outer_r: float = r * 0.92
	var inner_r: float = outer_r * 0.381966
	var pts: PackedVector2Array = PackedVector2Array()
	pts.resize(10)
	for i in range(10):
		var ang: float = -PI * 0.5 + float(i) * PI * 0.2
		var rad: float = outer_r if (i % 2 == 0) else inner_r
		pts[i] = c + Vector2(cos(ang), sin(ang)) * rad
	batch_polygon(pts, col)


# 24. PRONE: Low horizontal prone soldier silhouette + rifle + ground line
static func _draw_prone(c: Vector2, r: float, col: Color, lw: float) -> void:
	var limb_w: float = maxf(lw * 1.4, r * 0.16)
	# Head facing right, low to ground
	batch_circle(_pt(c, r, 0.30, 0.04), r * 0.16, col, 14)
	# Horizontal torso and outstretched legs
	var body_line: PackedVector2Array = _pts(c, r, [
		Vector2(-0.82, 0.42),
		Vector2(-0.20, 0.34),
		Vector2(0.20, 0.24),
	])
	batch_polyline(body_line, col, limb_w)
	# Propped elbow supporting rifle
	var arm_line: PackedVector2Array = _pts(c, r, [
		Vector2(0.14, 0.24),
		Vector2(0.36, 0.44),
		Vector2(0.56, 0.22),
	])
	batch_polyline(arm_line, col, lw * 1.15)
	# Forward rifle silhouette
	batch_line(_pt(c, r, 0.18, 0.14), _pt(c, r, 0.88, 0.12), col, maxf(lw * 1.1, r * 0.09))
	# Ground reference hairline
	var ground_col: Color = Color(col.r, col.g, col.b, col.a * 0.58)
	batch_line(_pt(c, r, -0.88, 0.60), _pt(c, r, 0.88, 0.60), ground_col, maxf(lw * 0.95, MIN_STROKE_WIDTH))
	# Subtle downward tactical chevron above back
	var chev: PackedVector2Array = _pts(c, r, [
		Vector2(-0.46, -0.44),
		Vector2(-0.22, -0.20),
		Vector2(0.02, -0.44),
	])
	batch_polyline(chev, Color(col.r, col.g, col.b, col.a * 0.82), lw * 1.05)


# 25. PING: Tactical diamond target reticle + bottom location pointer chevron
static func _draw_ping(c: Vector2, r: float, col: Color, lw: float) -> void:
	var stroke: float = maxf(lw * 1.15, r * 0.11)
	var diamond: PackedVector2Array = _pts(c, r, [
		Vector2(0.0, -0.84),
		Vector2(0.64, -0.20),
		Vector2(0.0, 0.44),
		Vector2(-0.64, -0.20),
		Vector2(0.0, -0.84),
	])
	batch_polyline(diamond, col, stroke)
	# Center target lock dot
	batch_circle(_pt(c, r, 0.0, -0.20), maxf(r * 0.14, 2.0), col, 12)
	# Side horizontal ticks
	var tick_col: Color = Color(col.r, col.g, col.b, col.a * 0.72)
	batch_line(_pt(c, r, -0.92, -0.20), _pt(c, r, -0.72, -0.20), tick_col, lw)
	batch_line(_pt(c, r, 0.72, -0.20), _pt(c, r, 0.92, -0.20), tick_col, lw)
	# Downward tactical location chevron
	var chev: PackedVector2Array = _pts(c, r, [
		Vector2(-0.34, 0.56),
		Vector2(0.0, 0.90),
		Vector2(0.34, 0.56),
	])
	batch_polyline(chev, col, stroke)


# 26. BANDAGE: Clean medical cross inside sterile field dressing pad
static func _draw_bandage(c: Vector2, r: float, col: Color, lw: float) -> void:
	var pad_rect: Rect2 = Rect2(c.x - r * 0.84, c.y - r * 0.54, r * 1.68, r * 1.08)
	var stroke: float = maxf(lw * 1.1, r * 0.10)
	batch_rect_outline(pad_rect, col, stroke)
	# Gauze roll fold seams on left & right flaps
	var seam_col: Color = Color(col.r, col.g, col.b, col.a * 0.52)
	batch_line(_pt(c, r, -0.48, -0.50), _pt(c, r, -0.48, 0.50), seam_col, maxf(lw * 0.85, MIN_STROKE_WIDTH))
	batch_line(_pt(c, r, 0.48, -0.50), _pt(c, r, 0.48, 0.50), seam_col, maxf(lw * 0.85, MIN_STROKE_WIDTH))
	# Crisp center medical cross
	var arm_len: float = r * 0.34
	var arm_hw: float = r * 0.11
	batch_rect_filled(Rect2(c.x - arm_hw, c.y - arm_len, arm_hw * 2.0, arm_len * 2.0), col)
	batch_rect_filled(Rect2(c.x - arm_len, c.y - arm_hw, arm_len * 2.0, arm_hw * 2.0), col)


# 27. FIRE_MODE: Triple rifle cartridge stack (FULL AUTO)
static func _draw_fire_mode(c: Vector2, r: float, col: Color, lw: float) -> void:
	var xs: Array[float] = [-0.54, 0.0, 0.54]
	for x_off in xs:
		_draw_vertical_cartridge(c, r, x_off, 0.16, col, lw)


# 28. FIRE_MODE_SEMI: Single centered cartridge with selector brackets (SEMI)
static func _draw_fire_mode_semi(c: Vector2, r: float, col: Color, lw: float) -> void:
	_draw_vertical_cartridge(c, r, 0.0, 0.21, col, lw)
	var soft: Color = Color(col.r, col.g, col.b, col.a * 0.58)
	var br_l: PackedVector2Array = _pts(c, r, [
		Vector2(-0.46, -0.48),
		Vector2(-0.68, -0.48),
		Vector2(-0.68, 0.48),
		Vector2(-0.46, 0.48),
	])
	var br_r: PackedVector2Array = _pts(c, r, [
		Vector2(0.46, -0.48),
		Vector2(0.68, -0.48),
		Vector2(0.68, 0.48),
		Vector2(0.46, 0.48),
	])
	batch_polyline(br_l, soft, lw)
	batch_polyline(br_r, soft, lw)


static func _draw_vertical_cartridge(c: Vector2, r: float, x_off: float, half_w: float, col: Color, lw: float) -> void:
	var poly: PackedVector2Array = _pts(c, r, [
		Vector2(x_off, -0.74),
		Vector2(x_off + half_w, -0.26),
		Vector2(x_off + half_w, 0.54),
		Vector2(x_off - half_w, 0.54),
		Vector2(x_off - half_w, -0.26),
	])
	batch_polygon(poly, col)
	batch_line(_pt(c, r, x_off - half_w * 1.15, 0.68), _pt(c, r, x_off + half_w * 1.15, 0.68), col, maxf(lw * 1.05, MIN_STROKE_WIDTH))


# 29. LAYOUT: 4-corner HUD grid & control zone icon
static func _draw_layout(c: Vector2, r: float, col: Color, lw: float) -> void:
	var stroke: float = maxf(lw * 1.1, r * 0.10)
	# Four crisp corner brackets
	var tl: PackedVector2Array = _pts(c, r, [Vector2(-0.84, -0.34), Vector2(-0.84, -0.84), Vector2(-0.34, -0.84)])
	var tr: PackedVector2Array = _pts(c, r, [Vector2(0.34, -0.84), Vector2(0.84, -0.84), Vector2(0.84, -0.34)])
	var bl: PackedVector2Array = _pts(c, r, [Vector2(-0.84, 0.34), Vector2(-0.84, 0.84), Vector2(-0.34, 0.84)])
	var br: PackedVector2Array = _pts(c, r, [Vector2(0.34, 0.84), Vector2(0.84, 0.84), Vector2(0.84, 0.34)])
	batch_polyline(tl, col, stroke)
	batch_polyline(tr, col, stroke)
	batch_polyline(bl, col, stroke)
	batch_polyline(br, col, stroke)
	# Inner HUD preview: top compass hairline + two bottom thumb control circles + center crosshair
	var soft: Color = Color(col.r, col.g, col.b, col.a * 0.72)
	batch_line(_pt(c, r, -0.34, -0.48), _pt(c, r, 0.34, -0.48), soft, lw)
	batch_arc(_pt(c, r, -0.36, 0.30), r * 0.22, 0.0, TAU, 14, col, lw)
	batch_arc(_pt(c, r, 0.36, 0.30), r * 0.22, 0.0, TAU, 14, col, lw)
	batch_line(_pt(c, r, -0.14, -0.06), _pt(c, r, 0.14, -0.06), soft, maxf(lw * 0.85, MIN_STROKE_WIDTH))
	batch_line(_pt(c, r, 0.0, -0.20), _pt(c, r, 0.0, 0.08), soft, maxf(lw * 0.85, MIN_STROKE_WIDTH))


# 30. STEALTH: Fanning jungle grass blades concealment silhouette
static func _draw_stealth(c: Vector2, r: float, col: Color, lw: float) -> void:
	# Center tall blade
	var b_mid: PackedVector2Array = _pts(c, r, [
		Vector2(-0.11, 0.66),
		Vector2(0.0, -0.84),
		Vector2(0.11, 0.66),
	])
	# Mid-left blade curving left
	var b_ml: PackedVector2Array = _pts(c, r, [
		Vector2(-0.28, 0.66),
		Vector2(-0.46, -0.56),
		Vector2(-0.12, 0.66),
	])
	# Mid-right blade curving right
	var b_mr: PackedVector2Array = _pts(c, r, [
		Vector2(0.12, 0.66),
		Vector2(0.46, -0.56),
		Vector2(0.28, 0.66),
	])
	# Outer-left low blade
	var b_ol: PackedVector2Array = _pts(c, r, [
		Vector2(-0.50, 0.66),
		Vector2(-0.84, -0.14),
		Vector2(-0.32, 0.66),
	])
	# Outer-right low blade
	var b_or: PackedVector2Array = _pts(c, r, [
		Vector2(0.32, 0.66),
		Vector2(0.84, -0.14),
		Vector2(0.50, 0.66),
	])
	batch_polygon(b_mid, col)
	batch_polygon(b_ml, col)
	batch_polygon(b_mr, col)
	batch_polygon(b_ol, Color(col.r, col.g, col.b, col.a * 0.85))
	batch_polygon(b_or, Color(col.r, col.g, col.b, col.a * 0.85))
	batch_line(_pt(c, r, -0.78, 0.72), _pt(c, r, 0.78, 0.72), Color(col.r, col.g, col.b, col.a * 0.65), maxf(lw * 0.95, MIN_STROKE_WIDTH))


# 31. DOWNLOAD: Downward arrow into open-top horizontal tray
static func _draw_download(c: Vector2, r: float, col: Color, lw: float) -> void:
	var stroke: float = maxf(lw * 1.25, r * 0.14)
	batch_line(_pt(c, r, 0.0, -0.78), _pt(c, r, 0.0, 0.06), col, stroke)
	_draw_arrowhead(_pt(c, r, 0.0, 0.36), Vector2.DOWN, r * 0.42, r * 0.40, col)
	var tray: PackedVector2Array = _pts(c, r, [
		Vector2(-0.76, 0.24),
		Vector2(-0.76, 0.72),
		Vector2(0.76, 0.72),
		Vector2(0.76, 0.24),
	])
	batch_polyline(tray, col, stroke)


# 32. TRASH: Clean military utility trash bin with lid & interior ribs
static func _draw_trash(c: Vector2, r: float, col: Color, lw: float) -> void:
	var stroke: float = maxf(lw * 1.15, r * 0.12)
	var handle: PackedVector2Array = _pts(c, r, [
		Vector2(-0.24, -0.56),
		Vector2(-0.24, -0.78),
		Vector2(0.24, -0.78),
		Vector2(0.24, -0.56),
	])
	batch_polyline(handle, col, maxf(lw * 1.05, r * 0.11))
	batch_line(_pt(c, r, -0.74, -0.54), _pt(c, r, 0.74, -0.54), col, maxf(lw * 1.25, r * 0.14))
	var bin: PackedVector2Array = _pts(c, r, [
		Vector2(-0.56, -0.44),
		Vector2(-0.44, 0.76),
		Vector2(0.44, 0.76),
		Vector2(0.56, -0.44),
	])
	batch_polyline(bin, col, stroke)
	var rib_col: Color = Color(col.r, col.g, col.b, col.a * 0.82)
	var rib_w: float = maxf(lw * 0.95, MIN_STROKE_WIDTH)
	batch_line(_pt(c, r, -0.18, -0.22), _pt(c, r, -0.14, 0.52), rib_col, rib_w)
	batch_line(_pt(c, r, 0.18, -0.22), _pt(c, r, 0.14, 0.52), rib_col, rib_w)


# 33. CHECK: Crisp bold checkmark tick
static func _draw_check(c: Vector2, r: float, col: Color, lw: float) -> void:
	var tick: PackedVector2Array = _pts(c, r, [
		Vector2(-0.74, 0.04),
		Vector2(-0.20, 0.58),
		Vector2(0.78, -0.52),
	])
	batch_polyline(tick, col, maxf(lw * 1.45, r * 0.19))


# 34. WARNING: Equilateral alert triangle with exclamation bar and dot
static func _draw_warning(c: Vector2, r: float, col: Color, lw: float) -> void:
	var stroke: float = maxf(lw * 1.2, r * 0.13)
	var tri: PackedVector2Array = _pts(c, r, [
		Vector2(0.0, -0.82),
		Vector2(0.86, 0.70),
		Vector2(-0.86, 0.70),
		Vector2(0.0, -0.82),
	])
	batch_polyline(tri, col, stroke)
	batch_line(_pt(c, r, 0.0, -0.34), _pt(c, r, 0.0, 0.18), col, maxf(lw * 1.35, r * 0.15))
	batch_circle(_pt(c, r, 0.0, 0.44), maxf(r * 0.11, 1.5), col, 12)


# 35. STORAGE: Dual stacked drive bays with status indicators
static func _draw_storage(c: Vector2, r: float, col: Color, lw: float) -> void:
	var stroke: float = maxf(lw * 1.15, r * 0.12)
	var top_bay: Rect2 = Rect2(c.x - r * 0.78, c.y - r * 0.66, r * 1.56, r * 0.52)
	var bot_bay: Rect2 = Rect2(c.x - r * 0.78, c.y + r * 0.14, r * 1.56, r * 0.52)
	batch_rect_outline(top_bay, col, stroke)
	batch_rect_outline(bot_bay, col, stroke)
	var vent_col: Color = Color(col.r, col.g, col.b, col.a * 0.76)
	var vent_w: float = maxf(lw * 0.95, MIN_STROKE_WIDTH)
	batch_line(_pt(c, r, -0.52, -0.40), _pt(c, r, -0.02, -0.40), vent_col, vent_w)
	batch_line(_pt(c, r, -0.52, 0.40), _pt(c, r, -0.02, 0.40), vent_col, vent_w)
	var led_r: float = maxf(r * 0.10, 1.5)
	batch_circle(_pt(c, r, 0.48, -0.40), led_r, col, 12)
	batch_circle(_pt(c, r, 0.48, 0.40), led_r, col, 12)
	var strut_col: Color = Color(col.r, col.g, col.b, col.a * 0.45)
	batch_line(_pt(c, r, -0.46, -0.10), _pt(c, r, -0.46, 0.10), strut_col, vent_w)
	batch_line(_pt(c, r, 0.46, -0.10), _pt(c, r, 0.46, 0.10), strut_col, vent_w)


# 36. WIFI_OFF: Concentric radio signal arcs crossed by diagonal slash
static func _draw_wifi_off(c: Vector2, r: float, col: Color, lw: float) -> void:
	var origin: Vector2 = _pt(c, r, 0.0, 0.58)
	var arc_col: Color = Color(col.r, col.g, col.b, col.a * 0.68)
	var arc_w: float = maxf(lw * 1.05, r * 0.11)
	var a_start: float = -PI * 0.78
	var a_end: float = -PI * 0.22
	batch_arc(origin, r * 0.44, a_start, a_end, 10, arc_col, arc_w)
	batch_arc(origin, r * 0.80, a_start, a_end, 14, arc_col, arc_w)
	batch_arc(origin, r * 1.16, a_start, a_end, 16, arc_col, arc_w)
	batch_circle(origin, maxf(r * 0.12, 1.6), arc_col, 12)
	batch_line(_pt(c, r, -0.78, -0.70), _pt(c, r, 0.78, 0.78), col, maxf(lw * 1.35, r * 0.15))


# 37. PLAY: Optically centered right-pointing triangle (Resume)
static func _draw_play(c: Vector2, r: float, col: Color) -> void:
	var tri: PackedVector2Array = _pts(c, r, [
		Vector2(-0.46, -0.68),
		Vector2(0.68, 0.0),
		Vector2(-0.46, 0.68),
	])
	batch_polygon(tri, col)


# 38. LEAN_LEFT: Tactical cover corner + angled left peek arrow/chevron
static func _draw_lean_left(c: Vector2, r: float, col: Color, lw: float) -> void:
	_draw_lean_directional(c, r, col, lw, -1.0)


# 39. LEAN_RIGHT: Tactical cover corner + angled right peek arrow/chevron
static func _draw_lean_right(c: Vector2, r: float, col: Color, lw: float) -> void:
	_draw_lean_directional(c, r, col, lw, 1.0)


static func _draw_lean_directional(c: Vector2, r: float, col: Color, lw: float, dir_sign: float) -> void:
	var wall_col: Color = Color(col.r, col.g, col.b, col.a * 0.60)
	var stroke: float = maxf(lw * 1.25, r * 0.14)

	# Vertical cover wall corner on the opposite side of the peek direction
	var wall_side: float = -dir_sign
	var wx0: float = c.x + wall_side * r * 0.28
	var wx1: float = c.x + wall_side * r * 0.58
	var wall_rect: Rect2 = Rect2(minf(wx0, wx1), c.y - r * 0.08, absf(wx1 - wx0), r * 0.86)
	batch_rect_filled(wall_rect, wall_col)

	# Horizontal corner top cap extending outward from cover edge
	var cap_x0: float = c.x + wall_side * r * 0.28
	var cap_x1: float = c.x + wall_side * r * 0.82
	var cap_rect: Rect2 = Rect2(minf(cap_x0, cap_x1), c.y - r * 0.08, absf(cap_x1 - cap_x0), r * 0.22)
	batch_rect_filled(cap_rect, wall_col)

	# Angled tactical leaning body/peek trajectory curving out around corner
	var stem: PackedVector2Array = _pts(c, r, [
		Vector2(wall_side * 0.02, 0.74),
		Vector2(dir_sign * 0.08, 0.08),
		Vector2(dir_sign * 0.44, -0.34),
	])
	batch_polyline(stem, col, stroke)

	# Crisp directional peek arrowhead pointing outward & upward
	var arrow_tip: Vector2 = _pt(c, r, dir_sign * 0.76, -0.60)
	var arrow_dir: Vector2 = Vector2(dir_sign * 0.78, -0.62)
	_draw_arrowhead(arrow_tip, arrow_dir, r * 0.44, r * 0.30, col)

	# Secondary outer peek chevron accent
	var chev_col: Color = Color(col.r, col.g, col.b, col.a * 0.78)
	var chev: PackedVector2Array = _pts(c, r, [
		Vector2(dir_sign * 0.82, -0.14),
		Vector2(dir_sign * 0.82, -0.66),
		Vector2(dir_sign * 0.30, -0.66),
	])
	batch_polyline(chev, chev_col, maxf(lw * 0.95, MIN_STROKE_WIDTH))


# 40. INSPECT: Tactical weapon inspection eye + precision check reticle brackets
static func _draw_inspect(c: Vector2, r: float, col: Color, lw: float) -> void:
	var stroke: float = maxf(lw * 1.15, r * 0.11)
	var steps: int = 10
	var upper: PackedVector2Array = PackedVector2Array()
	var lower: PackedVector2Array = PackedVector2Array()
	upper.resize(steps + 1)
	lower.resize(steps + 1)
	for i in range(steps + 1):
		var t: float = -1.0 + 2.0 * float(i) / float(steps)
		var x: float = t * 0.84
		var y_arch: float = 0.48 * cos(t * PI * 0.5)
		upper[i] = _pt(c, r, x, -y_arch)
		lower[i] = _pt(c, r, x, y_arch)
	batch_polyline(upper, col, stroke)
	batch_polyline(lower, col, stroke)

	# Iris reticle ring + center focal dot
	batch_arc(c, r * 0.31, 0.0, TAU, 18, col, stroke)
	batch_circle(c, maxf(r * 0.13, 1.8), col, 12)

	# Subtle tactical reticle corner ticks
	var tick_col: Color = Color(col.r, col.g, col.b, col.a * 0.62)
	var tw: float = maxf(lw * 0.90, MIN_STROKE_WIDTH)
	batch_polyline(_pts(c, r, [Vector2(-0.84, -0.46), Vector2(-0.84, -0.76), Vector2(-0.54, -0.76)]), tick_col, tw)
	batch_polyline(_pts(c, r, [Vector2(0.54, -0.76), Vector2(0.84, -0.76), Vector2(0.84, -0.46)]), tick_col, tw)
	batch_polyline(_pts(c, r, [Vector2(-0.84, 0.46), Vector2(-0.84, 0.76), Vector2(-0.54, 0.76)]), tick_col, tw)
	batch_polyline(_pts(c, r, [Vector2(0.54, 0.76), Vector2(0.84, 0.76), Vector2(0.84, 0.46)]), tick_col, tw)


# 41. GRAPHICS: Tactical display monitor frame + tiered visual quality layers
static func _draw_graphics(c: Vector2, r: float, col: Color, lw: float) -> void:
	var stroke: float = maxf(lw * 1.15, r * 0.11)
	var frame: Rect2 = Rect2(c.x - r * 0.84, c.y - r * 0.68, r * 1.68, r * 1.06)
	batch_rect_outline(frame, col, stroke)

	# Monitor neck and base
	batch_line(_pt(c, r, 0.0, 0.38), _pt(c, r, 0.0, 0.72), col, maxf(lw * 1.25, r * 0.12))
	batch_line(_pt(c, r, -0.44, 0.72), _pt(c, r, 0.44, 0.72), col, stroke)

	# Three ascending graphics-tier bars inside viewport
	var soft: Color = Color(col.r, col.g, col.b, col.a * 0.72)
	batch_rect_filled(Rect2(c.x - r * 0.56, c.y - r * 0.02, r * 0.26, r * 0.24), soft)
	batch_rect_filled(Rect2(c.x - r * 0.13, c.y - r * 0.22, r * 0.26, r * 0.44), Color(col.r, col.g, col.b, col.a * 0.86))
	batch_rect_filled(Rect2(c.x + r * 0.30, c.y - r * 0.44, r * 0.26, r * 0.66), col)


# 42. GYRO: Precision gyroscope ring, tilted orbital axis & central gimbal hub
static func _draw_gyro(c: Vector2, r: float, col: Color, lw: float) -> void:
	var stroke: float = maxf(lw * 1.10, r * 0.10)
	# Outer circular gimbal ring
	batch_arc(c, r * 0.70, 0.0, TAU, 24, col, stroke)

	# Tilted orbital gyro ellipse
	var tilt: float = deg_to_rad(-28.0)
	var ct: float = cos(tilt)
	var st: float = sin(tilt)
	var segs: int = 20
	var orbit: PackedVector2Array = PackedVector2Array()
	orbit.resize(segs + 1)
	for i in range(segs + 1):
		var a: float = TAU * float(i) / float(segs)
		var lx: float = cos(a) * r * 0.88
		var ly: float = sin(a) * r * 0.30
		orbit[i] = c + Vector2(lx * ct - ly * st, lx * st + ly * ct)
	batch_polyline(orbit, Color(col.r, col.g, col.b, col.a * 0.84), maxf(lw * 0.95, MIN_STROKE_WIDTH))

	# Vertical spin axis + hub
	var axis_col: Color = Color(col.r, col.g, col.b, col.a * 0.62)
	batch_line(_pt(c, r, 0.0, -0.92), _pt(c, r, 0.0, 0.92), axis_col, maxf(lw * 0.90, MIN_STROKE_WIDTH))
	batch_circle(c, maxf(r * 0.16, 2.0), col, 12)


# 43. DIFFICULTY: Fortified military shield + centered star + lower rank chevron
static func _draw_difficulty(c: Vector2, r: float, col: Color, lw: float) -> void:
	var shield: PackedVector2Array = _pts(c, r, [
		Vector2(0.0, -0.88),
		Vector2(0.74, -0.58),
		Vector2(0.70, 0.14),
		Vector2(0.38, 0.60),
		Vector2(0.0, 0.90),
		Vector2(-0.38, 0.60),
		Vector2(-0.70, 0.14),
		Vector2(-0.74, -0.58),
		Vector2(0.0, -0.88),
	])
	batch_polyline(shield, col, maxf(lw * 1.20, r * 0.12))
	_draw_star(_pt(c, r, 0.0, -0.14), r * 0.42, col)
	var chev: PackedVector2Array = _pts(c, r, [
		Vector2(-0.36, 0.34),
		Vector2(0.0, 0.56),
		Vector2(0.36, 0.34),
	])
	batch_polyline(chev, Color(col.r, col.g, col.b, col.a * 0.85), maxf(lw * 1.05, MIN_STROKE_WIDTH))


static func _draw_fallback_diamond(c: Vector2, r: float, col: Color, lw: float) -> void:
	var pts: PackedVector2Array = _pts(c, r, [
		Vector2(0.0, -0.70),
		Vector2(0.70, 0.0),
		Vector2(0.0, 0.70),
		Vector2(-0.70, 0.0),
		Vector2(0.0, -0.70),
	])
	batch_polyline(pts, col, lw)
	batch_circle(c, maxf(r * 0.12, 1.8), col, 10)
