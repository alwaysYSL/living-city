shader_type spatial;
// Material blockout gedung: warna dari instance color (MultiMesh), ditambah pola jendela
// per lantai agar skala tinggi gedung terbaca dari sudut pandang pemain.
render_mode diffuse_lambert, specular_disabled;

uniform float floor_height = 3.2;
uniform float bay_width = 3.0;
uniform float window_darkness = 0.38;

varying vec3 local_m;
varying vec3 local_n;
varying float world_y;

void vertex() {
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	local_m = VERTEX * scale;
	local_n = NORMAL;
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	float wall = step(abs(local_n.y), 0.5);
	float u = abs(local_n.x) > 0.5 ? local_m.z : local_m.x;
	float fy = fract(world_y / floor_height);
	float fu = fract(u / bay_width);
	float window = step(0.3, fy) * step(fy, 0.85) * step(0.18, fu) * step(fu, 0.82);
	// Warna instance berasal dari palet sRGB; ubah ke linear.
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = base * mix(1.0, 1.0 - window_darkness, window * wall);
	ROUGHNESS = 0.9;
}
