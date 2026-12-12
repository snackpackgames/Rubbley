// PROTOTYPE (throwaway): face shader copied from prototype/expression-layering (Rubbley#61).
// One quad, one atlas, one draw call. Eyes, pupils, brows and mouth are each
// one atlas cell; the shader composites them. Gaze moves only the pupils,
// and pupils only show on the white of the current eye frame, so a blink
// (closed eye frame) hides them with no extra art.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D atlas : source_color, filter_linear, repeat_disable;
uniform vec2 grid = vec2(8.0, 4.0);
uniform float pupil_reach = 0.05;

// x = eye frame, y = pupil frame (-1 = none), z = brow frame, w = mouth frame
instance uniform vec4 frames = vec4(0.0, 8.0, 10.0, 15.0);
instance uniform vec2 gaze = vec2(0.0);
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float silhouette = 0.0;  // 1 = flat tint (the face's shadow)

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

void fragment() {
	vec2 uv = UV;
	vec4 col = cell(frames.x, uv);
	vec4 pup = cell(frames.y, uv - vec2(gaze.x, -gaze.y) * pupil_reach);
	float white = col.a * step(0.85, min(col.r, min(col.g, col.b)));
	col = over(col, vec4(pup.rgb, pup.a * white));
	col = over(col, cell(frames.z, uv));
	col = over(col, cell(frames.w, uv));
	ALBEDO = mix(col.rgb * tint.rgb, tint.rgb, silhouette);
	ALPHA = col.a * tint.a;
}
