shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#include "res://assets/field_world/character_sightline.gdshaderinc"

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
varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (covers_field_actor(world_position, FRAGCOORD.xy, INV_VIEW_MATRIX[2].xyz)) {
		discard;
	}
	vec3 albedo = ultra_filter ? texture(paint_ultra, UV).rgb : texture(paint, UV).rgb;
	ALBEDO = albedo * tint.rgb * (vertex_paint ? COLOR.rgb : vec3(1.0));
	ROUGHNESS = roughness;
	METALLIC = metalness;
	if (has_roughness_map) {
		vec4 surface_map = texture(roughness_map, UV);
		ROUGHNESS *= dot(surface_map, roughness_channel);
		if (packed_surface_map) {
			METALLIC *= dot(surface_map, metalness_channel);
		}
	}
	if (has_metalness_map && !packed_surface_map) {
		METALLIC *= dot(texture(metalness_map, UV), metalness_channel);
	}
	SPECULAR = specular;
	vec3 fill = emission.rgb;
	if (has_emission_map) {
		vec3 mapped = texture(emission_map, UV).rgb;
		fill = multiply_emission ? fill * mapped : fill + mapped;
	}
	EMISSION = fill * emission_energy;
	if (has_relief) {
		NORMAL_MAP = ultra_filter ? texture(relief_ultra, UV).rgb : texture(relief, UV).rgb;
		NORMAL_MAP_DEPTH = relief_depth;
	}
}
