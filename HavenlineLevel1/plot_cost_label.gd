extends RefCounted
## Ground-pad price: resource icon and amount side by side.
## Width comes from the live font and the icon texture, then the pair is centered.

## World gap between the icon's right edge and the amount's left edge.
const GAP := 0.12
## World gap between one amount and the next resource's icon.
const PAIR_GAP := 0.18

static func text_width(number: Label3D) -> float:
	if number == null or number.text.is_empty():
		return 0.0
	var font := number.font if number.font != null else ThemeDB.fallback_font
	if font == null:
		return 0.0
	var pixels := font.get_string_size(number.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, number.font_size).x
	return pixels * number.pixel_size

static func icon_width(icon: Sprite3D) -> float:
	if icon == null or icon.texture == null:
		return 0.0
	return float(icon.texture.get_width()) * icon.pixel_size

static func reflow(row: Node3D) -> void:
	if row == null:
		return
	var icons: Array[Sprite3D] = []
	var numbers: Array[Label3D] = []
	for child in row.get_children():
		if child is Label3D:
			var icon := row.get_node_or_null(String(child.name) + "_icon") as Sprite3D
			if icon == null:
				continue
			icons.append(icon)
			numbers.append(child)
	var count := numbers.size()
	if count == 0:
		return
	var limit: float = row.get_meta(&"content_width", INF)
	var pair_gap := 0.22 if is_finite(limit) else GAP
	var between := 0.24 if is_finite(limit) else PAIR_GAP
	var per_line := ceili(count / 2.0) if count >= 4 and is_finite(limit) else count
	for first in range(0, count, per_line):
		var last := mini(count, first + per_line)
		var icon_sizes: PackedFloat32Array = []
		var amount_sizes: PackedFloat32Array = []
		var spacing := between * float(last - first - 1) + pair_gap * float(last - first)
		var content := 0.0
		for i in range(first, last):
			var icon := icons[i]
			var amount := numbers[i]
			if is_finite(limit):
				# Restore the default before measuring each new bill.
				icon.pixel_size = 0.0030
				amount.pixel_size = 0.0068
			icon_sizes.append(icon_width(icon))
			amount_sizes.append(text_width(amount))
			content += icon_sizes[-1] + amount_sizes[-1]
		var fit := minf(1.0, maxf(0.001, limit - spacing) / maxf(0.001, content))
		var cursor := -(spacing + content * fit) * 0.5
		var z := -0.28 if per_line < count and first == 0 else (0.28 if per_line < count else 0.0)
		for i in range(first, last):
			var number := numbers[i]
			var icon := icons[i]
			var icon_w := icon_sizes[i - first] * fit
			var text_w := amount_sizes[i - first] * fit
			number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			if is_finite(limit):
				icon.pixel_size *= fit
				number.pixel_size *= fit
			icon.position.x = cursor + icon_w * 0.5
			number.position.x = cursor + icon_w + pair_gap + text_w * 0.5
			icon.position.z = z
			number.position.z = z
			cursor += icon_w + text_w + pair_gap + between
