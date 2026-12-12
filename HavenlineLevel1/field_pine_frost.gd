extends RefCounted
## Frost-blue winter spruce foliage for the reference-forest PBR pines.
##
## The B16 PBR pine atlas paints the needle boughs olive green. Kaleb prefers
## the frost-blue winter pines, so the shared albedo atlas is recoloured once at
## load: olive needle pixels shift in hue toward a muted frost blue while the
## snow caps, bark strips and dark background keep their authored colours.
## Procedural, no new binaries; crown, lip, grove batches and sightline
## cutaways all sample the same recoloured atlas.
const FROSTED := &"havenline_frost_blue_needles"
# Target needle hue (degrees), saturation and value scales.
const NEEDLE_HUE := 201.0
const NEEDLE_SATURATION := 0.95
const NEEDLE_VALUE := 1.04
# Needle pixels sit in the yellow-green to green hue band, are saturated
# enough to be foliage, and are darker than the snow caps.
const HUE_LOW := 40.0
const HUE_HIGH := 135.0
const HUE_FEATHER := 15.0
static var recoloured := {}

static func _smooth(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

static func recolour_image(image: Image) -> void:
	if image.is_compressed(): image.decompress()
	var had_mipmaps := image.has_mipmaps()
	if had_mipmaps: image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	var data := image.get_data()
	var count := image.get_width() * image.get_height()
	for p in count:
		var o := p * 4
		var r := data[o] / 255.0
		var g := data[o + 1] / 255.0
		var b := data[o + 2] / 255.0
		var mx: float = maxf(r, maxf(g, b))
		var mn: float = minf(r, minf(g, b))
		var d := mx - mn
		if d <= 0.02 or mx <= 0.02: continue
		var hue := 0.0
		if mx == r: hue = fposmod((g - b) / d, 6.0)
		elif mx == g: hue = (b - r) / d + 2.0
		else: hue = (r - g) / d + 4.0
		hue *= 60.0
		var sat := d / mx
		var w := _smooth(HUE_LOW, HUE_LOW + HUE_FEATHER, hue) * (1.0 - _smooth(HUE_HIGH - HUE_FEATHER, HUE_HIGH, hue))
		w *= _smooth(0.08, 0.18, sat) * (1.0 - _smooth(0.74, 0.86, mx))
		if w <= 0.001: continue
		var nh := fposmod(hue + w * (NEEDLE_HUE - hue), 360.0) / 60.0
		var ns := clampf(sat * (1.0 + w * (NEEDLE_SATURATION - 1.0)), 0.0, 1.0)
		var nv := clampf(mx * (1.0 + w * (NEEDLE_VALUE - 1.0)), 0.0, 1.0)
		var c := nv * ns
		var x := c * (1.0 - absf(fposmod(nh, 2.0) - 1.0))
		var m := nv - c
		var rr := 0.0
		var gg := 0.0
		var bb := 0.0
		if nh < 1.0: rr = c; gg = x
		elif nh < 2.0: rr = x; gg = c
		elif nh < 3.0: gg = c; bb = x
		elif nh < 4.0: gg = x; bb = c
		elif nh < 5.0: rr = x; bb = c
		else: rr = c; bb = x
		data[o] = int(round((rr + m) * 255.0))
		data[o + 1] = int(round((gg + m) * 255.0))
		data[o + 2] = int(round((bb + m) * 255.0))
	var out := Image.create_from_data(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8, data)
	if had_mipmaps: out.generate_mipmaps()
	image.copy_from(out)

static func frost_material(material: Material) -> void:
	var paint := material as BaseMaterial3D
	if paint == null or paint.albedo_texture == null or paint.has_meta(FROSTED): return
	var source := paint.albedo_texture
	if not recoloured.has(source):
		var image := source.get_image()
		if image == null: return
		recolour_image(image)
		recoloured[source] = ImageTexture.create_from_image(image)
	paint.albedo_texture = recoloured[source]
	paint.set_meta(FROSTED, true)

## Recolour the crown and lip foliage of every reference-forest pine source once.
static func frost_reference_forest(sources: Array) -> int:
	var frosted := 0
	for path: String in sources:
		if not ResourceLoader.exists(path): continue
		var scene := load(path) as PackedScene
		if scene == null: continue
		var probe := scene.instantiate()
		for part: MeshInstance3D in probe.find_children("*", "MeshInstance3D", true, false):
			if part.mesh == null: continue
			for i in part.mesh.get_surface_count():
				var material := part.mesh.surface_get_material(i)
				if material and material.resource_name.to_lower() in ["crown", "lip"] and not material.has_meta(FROSTED):
					frost_material(material)
					frosted += 1
		probe.free()
	return frosted
