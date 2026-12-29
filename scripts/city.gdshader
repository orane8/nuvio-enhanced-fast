shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
// Kingston skyline backdrop (OSM buildings). UV = metre-based repeat inside one 4x4 atlas tile,
// UV2.x = atlas tile index, UV2.y = paint tint index (glTF flips V, so tint = round(0.5 - UV2.y)).
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D emis : source_color, filter_linear_mipmap, repeat_disable;
uniform float emit_strength = 0.0;
uniform float brightness = 1.0;

const vec3 TINTS[14] = vec3[14](
	vec3(1.0, 0.97, 0.9), vec3(1.0, 0.92, 0.62), vec3(1.0, 0.8, 0.66), vec3(0.72, 0.95, 0.8),
	vec3(0.68, 0.86, 1.0), vec3(1.0, 0.72, 0.68), vec3(1.0, 1.0, 1.0), vec3(0.86, 0.78, 1.0),
	vec3(0.82, 1.0, 0.62), vec3(0.95, 0.66, 0.5), vec3(0.98, 0.85, 0.5), vec3(0.8, 0.8, 0.8),
	vec3(0.7, 0.95, 0.95), vec3(1.0, 0.85, 0.65));

void fragment() {
	int tile = clamp(int(floor(UV2.x)), 0, 15);
	int tint = clamp(int(round(0.5 - UV2.y)), 0, 13);
	vec2 cell = vec2(float(tile % 4), float(tile / 4));
	vec2 f = clamp(fract(UV), vec2(0.004), vec2(0.996));
	if (tile == 13) f.y = 1.0 - f.y;
	vec2 auv = (cell + f) * 0.25;
	vec2 dx = dFdx(UV) * 0.25; vec2 dy = dFdy(UV) * 0.25;
	vec4 a = textureGrad(atlas, auv, dx, dy);
	vec3 t = TINTS[tint];
	vec3 col = a.rgb;
	if (tile == 0 || tile == 4) col *= t;
	else if (tile == 2 || tile == 6) col *= mix(vec3(1.0), t, 0.6);
	else if (tile < 8) col *= mix(vec3(1.0), t, 0.25);
	ALBEDO = col * brightness;
	ROUGHNESS = clamp(a.a, 0.05, 1.0);
	METALLIC = (tile == 2 || tile == 6) ? 0.35 : 0.0;
	SPECULAR = 0.4;
	EMISSION = textureGrad(emis, auv, dx, dy).rgb * emit_strength;
}
