// PROTOTYPE (throwaway): variant A, whole frames.
// One quad, one atlas, one draw call. Each cell is a complete face; the frame
// index picks one. Gaze can't move the pupils without gaze frames, so only
// the face's drift (shared with B) shows where it looks.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D atlas : source_color, filter_linear, repeat_disable;
uniform vec2 grid = vec2(16.0, 7.0);

instance uniform float frame = 0.0;
instance uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	vec2 c = vec2(mod(frame, grid.x), floor(frame / grid.x));
	vec4 col = texture(atlas, (c + UV) / grid);
	ALBEDO = col.rgb * tint.rgb;
	ALPHA = col.a * tint.a;
}
