shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#include "res://assets/field_world/character_sightline.gdshaderinc"
global uniform vec4 field_combat_a;
global uniform vec4 field_combat_b;
global uniform vec4 field_combat_c;
global uniform vec4 field_combat_d;
global uniform vec4 field_combat_rims;

uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D paint_ultra : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D relief_ultra : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 emission : source_color;
uniform float emission_energy;
uniform sampler2D emission_map : source_color, filter_linear, repeat_enable;
uniform bool has_emission_map;
uniform bool multiply_emission;
uniform float roughness = 1.0;
uniform float metalness;
uniform sampler2D roughness_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D metalness_map : filter_linear_mipmap, repeat_enable;
uniform bool has_roughness_map;
uniform bool has_metalness_map;
uniform bool packed_surface_map;
uniform vec4 roughness_channel;
uniform vec4 metalness_channel;
uniform float specular = 0.5;
uniform float relief_depth = 1.0;
uniform bool has_relief;
uniform bool vertex_paint;
uniform bool ultra_filter;
// Object-space triplanar mapping, mirrored from BaseMaterial3D (pine bark).
uniform bool triplanar;
uniform vec3 triplanar_scale = vec3(1.0);
uniform vec3 triplanar_offset;
uniform float triplanar_sharpness = 1.0;
// Pine boughs are single cards. Their underside otherwise shows the mirrored
// snow cap as a flat pale slab through the aperture; shade it as needles.
uniform bool needle_underside;
varying vec3 world_position;
varying vec3 triplanar_pos;
varying vec3 triplanar_weights;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (triplanar) {
		TANGENT = vec3(0.0, 0.0, -1.0) * abs(NORMAL.x) + vec3(1.0, 0.0, 0.0) * abs(NORMAL.y) + vec3(1.0, 0.0, 0.0) * abs(NORMAL.z);
		TANGENT = normalize(TANGENT);
		BINORMAL = vec3(0.0, 1.0, 0.0) * abs(NORMAL.x) + vec3(0.0, 0.0, -1.0) * abs(NORMAL.y) + vec3(0.0, 1.0, 0.0) * abs(NORMAL.z);
		BINORMAL = normalize(BINORMAL);
		triplanar_weights = pow(abs(NORMAL), vec3(triplanar_sharpness));
		triplanar_weights /= max(dot(triplanar_weights, vec3(1.0)), 0.0001);
		triplanar_pos = (VERTEX * triplanar_scale + triplanar_offset) * vec3(1.0, -1.0, 1.0);
	}
}

// A macro, not a function: each sampler keeps its own filter/repeat/hint.
#define surface_sample(map, uv) (triplanar ? (texture(map, triplanar_pos.xy) * triplanar_weights.z + texture(map, triplanar_pos.xz) * triplanar_weights.y + texture(map, triplanar_pos.zy * vec2(-1.0, 1.0)) * triplanar_weights.x) : texture(map, uv))

float combat_clearance(vec4 observer, vec3 eye, float rim) {
	if (observer.w <= 0.0) return 0.0;
	// Feather over the outer 40% of the aperture in linear distance, so the
	// opening reads as a soft vignette rather than a hard milky disc.
	float clear_radius = rim * 0.60;
	float rim_sq = rim * rim;
	float extent = field_sightline_offset_sq(world_position, observer.xyz, eye, rim_sq);
	return (1.0 - field_sightline_feather(clear_radius, rim, extent)) * observer.w;
}

bool covers_resource_sightline(vec3 pass_direction, vec2 pixel) {
	vec3 eye = field_player_eye;
	if (dot(eye, pass_direction) < 0.999) return false;
	float radius_squared = field_sightline_offset_sq(world_position, field_player_feet, eye);
	if (field_survivor_a.w > 0.5) radius_squared = min(radius_squared, field_sightline_offset_sq(world_position, field_survivor_a.xyz, eye));
	if (field_survivor_b.w > 0.5) radius_squared = min(radius_squared, field_sightline_offset_sq(world_position, field_survivor_b.xyz, eye));
	float clear = 1.0 - field_sightline_feather(FIELD_SIGHTLINE_CLEAR, FIELD_SIGHTLINE_RIM, radius_squared);
	// A fully open aperture already discards this fragment at every dither
	// value. Avoid testing the rest of the observers for the same pixel.
	if (clear >= 1.0) return true;
	clear = max(clear, combat_clearance(field_combat_a, eye, field_combat_rims.x));
	if (clear >= 1.0) return true;
	clear = max(clear, combat_clearance(field_combat_b, eye, field_combat_rims.y));
	if (clear >= 1.0) return true;
	clear = max(clear, combat_clearance(field_combat_c, eye, field_combat_rims.z));
	if (clear >= 1.0) return true;
	clear = max(clear, combat_clearance(field_combat_d, eye, field_combat_rims.w));
	if (clear <= 0.0) return false;
	return field_sightline_dither(pixel) >= 1.0 - clear;
}

void fragment() {
	if (covers_resource_sightline(INV_VIEW_MATRIX[2].xyz, FRAGCOORD.xy)) {
		discard;
	}
	vec3 albedo = ultra_filter ? surface_sample(paint_ultra, UV).rgb : surface_sample(paint, UV).rgb;
	ALBEDO = albedo * tint.rgb * (vertex_paint ? COLOR.rgb : vec3(1.0));
	if (needle_underside && !FRONT_FACING) {
		float shade = dot(ALBEDO, vec3(0.299, 0.587, 0.114));
		ALBEDO = mix(vec3(0.085, 0.13, 0.085), vec3(0.17, 0.24, 0.15), clamp(shade * 0.6, 0.0, 1.0));
	}
	ROUGHNESS = roughness;
	METALLIC = metalness;
	if (has_roughness_map) {
		vec4 surface_map = surface_sample(roughness_map, UV);
		ROUGHNESS *= dot(surface_map, roughness_channel);
		if (packed_surface_map) {
			METALLIC *= dot(surface_map, metalness_channel);
		}
	}
	if (has_metalness_map && !packed_surface_map) {
		METALLIC *= dot(surface_sample(metalness_map, UV), metalness_channel);
	}
	SPECULAR = specular;
	vec3 fill = emission.rgb;
	if (has_emission_map) {
		vec3 mapped = texture(emission_map, UV).rgb;
		fill = multiply_emission ? fill * mapped : fill + mapped;
	}
	EMISSION = fill * emission_energy;
	if (has_relief) {
		NORMAL_MAP = ultra_filter ? surface_sample(relief_ultra, UV).rgb : surface_sample(relief, UV).rgb;
		NORMAL_MAP_DEPTH = relief_depth;
	}
}
