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
	var widths: PackedFloat32Array = PackedFloat32Array()
	widths.resize(count)
	var total := 0.0
	for i in count:
		var width := icon_width(icons[i]) + GAP + text_width(numbers[i])
		widths[i] = width
		total += width
	if count > 1:
		total += PAIR_GAP * float(count - 1)
	var cursor := -total * 0.5
	for i in count:
		var number := numbers[i]
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var icon_w := icon_width(icons[i])
		var text_w := text_width(number)
		var left := cursor
		icons[i].position.x = left + icon_w * 0.5
		number.position.x = left + icon_w + GAP + text_w * 0.5
		cursor += widths[i] + PAIR_GAP
