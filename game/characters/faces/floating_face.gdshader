// The Floating Face (#58, ADR 0023): one quad that composites a Face Style's eye, pupil,
// brow and mouth cells from its atlas. The material is shared by every face of one style;
// each face's state lives in instance uniforms only.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

// The style's packed parts.
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
// White where a part's colour is multiplied by the face's tint.
uniform sampler2D tint_mask : hint_default_black, filter_linear_mipmap, repeat_disable;
// The atlas's columns and rows.
uniform vec2 grid = vec2(1.0);
// How far full gaze moves the pupils, in cell UV units.
uniform float pupil_travel = 0.05;

// The hot rim round the holes a burning face opens (#142).
uniform vec3 burn_color : source_color = vec3(1.0, 0.55, 0.15);

// Eye, pupil, brow and mouth cells. -1 draws nothing.
instance uniform vec4 frames = vec4(-1.0);
// Where the pupils look, -1 to 1 on each axis, +y up.
instance uniform vec2 gaze = vec2(0.0);
// Multiplies the parts the tint mask covers.
instance uniform vec4 tint : source_color = vec4(1.0);
// The break-apart's dissolve, 0 to 1. Nothing happens at 0.
instance uniform float dissolve = 0.0;
// 0 none, 1 burn: noise holes eat the face, 2 pop: it fades while the script grows it.
instance uniform float dissolve_mode = 0.0;
// How far toward the camera the face is drawn, in metres, so it stays over its own body.
instance uniform float depth_pull = 0.0;

vec4 cell(float index, vec2 uv) {
	if (index < 0.0 || any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
		return vec4(0.0);
	}
	vec2 origin = vec2(mod(index, grid.x), floor(index / grid.x));
	vec2 atlas_uv = (origin + uv) / grid;
	vec4 color = texture(atlas, atlas_uv);
	float masked = texture(tint_mask, atlas_uv).r;
	color.rgb *= mix(vec3(1.0), tint.rgb, masked);
	return color;
}

vec4 over(vec4 below, vec4 above) {
	return vec4(mix(below.rgb, above.rgb, above.a), above.a + below.a * (1.0 - above.a));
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

void vertex() {
	vec4 view_position = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float distance_m = length(view_position.xyz);
	if (distance_m > 0.0) {
		// Moving along the view ray keeps the face's place on screen and changes only its
		// depth. It never pulls past the camera.
		float pull = min(depth_pull, max(distance_m - 0.05, 0.0));
		view_position.xyz -= view_position.xyz / distance_m * pull;
	}
	POSITION = PROJECTION_MATRIX * view_position;
}

void fragment() {
	vec4 color = cell(frames.x, UV);
	vec4 pupil = cell(frames.y, UV - vec2(gaze.x, -gaze.y) * pupil_travel);
	float white = color.a * step(0.85, min(color.r, min(color.g, color.b)));
	color = over(color, vec4(pupil.rgb, pupil.a * white));
	color = over(color, cell(frames.z, UV));
	color = over(color, cell(frames.w, UV));
	if (dissolve_mode > 0.5 && dissolve_mode < 1.5) {
		float n = value_noise(UV * 14.0) * 0.7 + value_noise(UV * 37.0) * 0.3;
		float edge = n - dissolve * 1.1;
		if (edge < 0.0) {
			discard;
		}
		color.rgb = mix(burn_color, color.rgb, smoothstep(0.0, 0.08, edge));
	} else if (dissolve_mode >= 1.5) {
		color.a *= 1.0 - dissolve;
	}
	ALBEDO = color.rgb;
	ALPHA = color.a;
}
