// PROTOTYPE (throwaway): face shader from prototype/break-apart (Rubbley#142), reused for Rubbley#220.
// a dissolve for the break-apart (Rubbley#142). One quad, one atlas, one draw call.
// dissolve_mode: 0 fade, 1 noise burn (holes eat the face, hot rim), 2 pop and
// 3 float away (both fade here; the script scales or lifts the quad).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D atlas : source_color, filter_linear, repeat_disable;
uniform vec2 grid = vec2(8.0, 4.0);
uniform float pupil_reach = 0.05;
uniform vec3 burn_color : source_color = vec3(1.0, 0.55, 0.15);

// x = eye frame, y = pupil frame (-1 = none), z = brow frame, w = mouth frame
instance uniform vec4 frames = vec4(0.0, 8.0, 10.0, 15.0);
instance uniform vec2 gaze = vec2(0.0);
instance uniform float dissolve = 0.0;
instance uniform float dissolve_mode = 0.0;

vec4 cell(float idx, vec2 uv) {
	if (idx < 0.0 || any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
		return vec4(0.0);
	}
	vec2 c = vec2(mod(idx, grid.x), floor(idx / grid.x));
	return texture(atlas, (c + uv) / grid);
}

vec4 over(vec4 dst, vec4 src) {
	return vec4(mix(dst.rgb, src.rgb, src.a), src.a + dst.a * (1.0 - src.a));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 uv = UV;
	vec4 col = cell(frames.x, uv);
	vec4 pup = cell(frames.y, uv - vec2(gaze.x, -gaze.y) * pupil_reach);
	float white = col.a * step(0.85, min(col.r, min(col.g, col.b)));
	col = over(col, vec4(pup.rgb, pup.a * white));
	col = over(col, cell(frames.z, uv));
	col = over(col, cell(frames.w, uv));
	if (dissolve_mode > 0.5 && dissolve_mode < 1.5) {
		float n = value_noise(uv * 14.0) * 0.7 + value_noise(uv * 37.0) * 0.3;
		float edge = n - dissolve * 1.1;
		if (edge < 0.0) {
			discard;
		}
		col.rgb = mix(burn_color, col.rgb, smoothstep(0.0, 0.08, edge));
	} else {
		col.a *= 1.0 - dissolve;
	}
	ALBEDO = col.rgb;
	ALPHA = col.a;
}
