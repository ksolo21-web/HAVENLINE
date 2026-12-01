shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Tints only the texels the coat mask marks. Unmasked texels keep the body albedo.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform sampler2D normal_tex : filter_linear_mipmap;
uniform sampler2D orm_tex : filter_linear_mipmap;
uniform sampler2D coat_mask : filter_linear;
uniform vec3 coat_tint : source_color = vec3(1.0, 1.0, 1.0);
uniform float coat_strength : hint_range(0.0, 1.0) = 0.85;

void fragment() {
	vec3 base = texture(albedo_tex, UV).rgb;
	float mask = clamp(texture(coat_mask, UV).r, 0.0, 1.0);
	vec3 tinted = mix(base, base * coat_tint, coat_strength);
	ALBEDO = mix(base, tinted, mask);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	AO = orm.r;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
}
