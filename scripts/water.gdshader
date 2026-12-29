shader_type spatial;
render_mode cull_disabled;
// Simple harbour water: scrolling normal waves + fresnel tint.
uniform vec3 deep : source_color = vec3(0.03, 0.09, 0.11);
uniform vec3 shallow : source_color = vec3(0.10, 0.22, 0.24);

float h(vec2 p) {
	return sin(p.x * 0.9 + TIME * 0.9) * 0.5 + sin(p.y * 1.3 - TIME * 0.7) * 0.35 + sin((p.x + p.y) * 2.3 + TIME * 1.6) * 0.15 + sin((p.x * 3.7 - p.y * 2.9) + TIME * 2.1) * 0.08;
}
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = wp.xz;
	float e = 0.05;
	float dx = h(p + vec2(e, 0.0)) - h(p - vec2(e, 0.0));
	float dz = h(p + vec2(0.0, e)) - h(p - vec2(0.0, e));
	vec3 n = normalize(vec3(-dx * 0.6, 1.0, -dz * 0.6));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(deep, shallow, 0.4 + 0.3 * h(p * 0.3));
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.6 + fres * 0.4;
}
