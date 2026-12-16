// PROTOTYPE (ticket 129). Draws every body's trail from one data texture: each row is
// one trail's ring buffer of samples (xyz = position, w = TrailHistory flag), and all
// rows share one head index, since every trail gains a sample on the same tick. The
// mesh is a fixed list of quads, one per segment, drawn once per row by a MultiMesh
// whose custom data carries the row's colour (rgb) and its row as (row + 0.5) / rows (a). A segment
// whose newer sample is empty or starts a new run collapses to nothing.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords;

uniform sampler2D samples : filter_nearest, repeat_disable;
uniform int capacity = 60;
uniform int rows = 64;
uniform int head = 0;
uniform float width_m = 0.3;

varying vec4 trail_color;

vec4 sample_back(int row, int steps_back) {
	// GLSL leaves % undefined for a negative operand, so keep both sides non-negative.
	int index = (head - steps_back + capacity) % capacity;
	return texelFetch(samples, ivec2(index, row), 0);
}

void vertex() {
	int row = int(INSTANCE_CUSTOM.a * float(rows));
	int segment = int(UV.x + 0.5);
	float end = UV.y;
	vec4 newer = sample_back(row, segment);
	vec4 older = sample_back(row, segment + 1);
	bool joined = newer.w > 0.5 && newer.w < 1.5 && older.w > 0.5 && segment + 1 < capacity;
	vec3 along = newer.xyz - older.xyz;
	along.y = 0.0;
	vec3 side = length(along) > 1e-5 ? normalize(vec3(-along.z, 0.0, along.x)) : vec3(0.0);
	float age = (float(segment) + end + 1.0) / float(capacity);
	vec3 point = mix(newer.xyz, older.xyz, end);
	point += side * UV2.x * 0.5 * width_m * (1.0 - age);
	VERTEX = joined ? point : vec3(0.0);
	trail_color = vec4(INSTANCE_CUSTOM.rgb, joined ? 1.0 - age : 0.0);
}

void fragment() {
	ALBEDO = trail_color.rgb;
	ALPHA = trail_color.a;
}
