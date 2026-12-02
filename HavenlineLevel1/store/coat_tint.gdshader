shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// UV is UV0, the same layout as Character1Fresh Image_0.
// Nearest sampling and no mipmaps, so a 0/255 mask does not bleed.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform sampler2D normal_tex : filter_linear_mipmap;
uniform sampler2D orm_tex : filter_linear_mipmap;
uniform sampler2D coat_mask : filter_nearest, repeat_disable;
uniform vec3 shell_color : source_color = vec3(1.0);
uniform vec3 accent_color : source_color = vec3(1.0);
uniform float value_scale = 1.0;
uniform float value_min = 0.0;
uniform float value_max = 1.0;

bool is_accent(vec3 base) {
	// Orange placket, tabs, hem and the grown fringe. Navy shell uses shell_color.
	return base.r > 0.57 && base.r > base.g + 0.15 && base.r > base.b + 0.20 && base.b < 0.40;
}

vec3 rgb_to_hsv(vec3 c) {
	vec4 k = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, k.wz), vec4(c.gb, k.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 hsv_to_rgb(vec3 c) {
	vec4 k = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + k.xyz) * 6.0 - k.www);
	return c.z * mix(k.xxx, clamp(p - k.xxx, 0.0, 1.0), c.y);
}

// Replace hue and saturation. Scale the original value so folds stay, then clamp.
vec3 recolor(vec3 base, vec3 target, float scale, float lo, float hi) {
	vec3 hsv = rgb_to_hsv(base);
	vec3 goal = rgb_to_hsv(target);
	hsv.x = goal.x;
	hsv.y = goal.y;
	hsv.z = clamp(hsv.z * scale, lo, hi);
	return hsv_to_rgb(hsv);
}

void fragment() {
	vec3 base = texture(albedo_tex, UV).rgb;
	float coat = step(0.5, texture(coat_mask, UV).r);
	vec3 tinted = is_accent(base)
		? recolor(base, accent_color, 1.0, 0.0, 1.0)
		: recolor(base, shell_color, value_scale, value_min, value_max);
	ALBEDO = mix(base, tinted, coat);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	AO = orm.r;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
}
