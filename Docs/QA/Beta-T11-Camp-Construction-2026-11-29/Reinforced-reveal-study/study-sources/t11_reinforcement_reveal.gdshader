shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D base_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D gloss_map : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D metal_map : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D glow_map : source_color, hint_default_black, filter_linear_mipmap_anisotropic;
uniform vec4 base_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.0);
uniform vec4 rough_channel = vec4(0, 1, 0, 0);
uniform vec4 metal_channel = vec4(0, 0, 1, 0);
uniform float surface_roughness = 1.0;
uniform float surface_metallic = 0.0;
uniform float glow_strength = 1.0;
uniform float normal_strength = 1.0;
uniform bool use_glow = false;
uniform bool glow_multiply = false;
uniform bool use_normal = false;
uniform float visible_top = -100.0;
varying float elevation;
void vertex() {
	elevation = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}
void fragment() {
	float offset = visible_top - elevation;
	if (offset < 0.0) {
		discard;
	}
	ALBEDO = texture(base_map, UV).rgb * base_color.rgb;
	ROUGHNESS = dot(texture(gloss_map, UV),rough_channel) * surface_roughness;
	METALLIC = dot(texture(metal_map, UV),metal_channel) * surface_metallic;
	if (use_normal) {
		NORMAL_MAP = texture(nrm_map, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
	if (use_glow) {
		vec3 paint = texture(glow_map, UV).rgb;
		EMISSION = (glow_multiply ? paint * glow_color.rgb : paint + glow_color.rgb) * glow_strength;
	}
	// Restrained, narrow warm construction edge on the actual authored surface.
	// This is only visible during the short reveal, not a permanent repaint.
	EMISSION += vec3(0.11,0.052,0.016) * (1.0 - smoothstep(0.003,0.06,offset));
}
