in vec2 v_uv;
uniform sampler2D u_sight;
uniform mat4 u_inv_vp;
uniform vec3 u_grid;
uniform float u_time;
uniform float u_blend;
layout(location = 0) out vec4 o_color;

float grain(vec2 p) {
    p = mod(p, 64.0);
    vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.11369, 0.13787));
    q += dot(q, q.yzx + 19.19);
    return fract((q.x + q.y) * q.z);
}
float noise2(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(grain(i), grain(i + vec2(1, 0)), f.x),
               mix(grain(i + vec2(0, 1)), grain(i + vec2(1)), f.x), f.y);
}
void main() {
    vec2 clip = v_uv * 2.0 - 1.0;
    vec4 near4 = u_inv_vp * vec4(clip, -1.0, 1.0);
    vec4 far4 = u_inv_vp * vec4(clip, 1.0, 1.0);
    vec3 origin = near4.xyz / near4.w;
    vec3 ray = far4.xyz / far4.w - origin;
    if (ray.y >= -0.0001) discard;
    vec2 world = origin.xz - ray.xz * (origin.y / ray.y);
    // The rolling bank is anchored to the ground. Two drifting currents tear the edge into wisps.
    vec2 flow = vec2(u_time * 0.12, -u_time * 0.08);
    vec2 curl = vec2(noise2(world * 0.125 + flow), noise2(world * 0.0625 - flow + 31.7));
    vec2 uv = ((world - u_grid.xy) / u_grid.z + (curl - 0.5) * 0.75) / 32.0;
    float density = 1.0;
    if (all(greaterThanEqual(uv, vec2(0))) && all(lessThanEqual(uv, vec2(1))))
    {
        vec2 samples = texture(u_sight, uv).rg;
        density = mix(samples.r, samples.g, smoothstep(0.0, 1.0, u_blend));
    }
    if (density < 0.003) discard;
    float billow = noise2(world * 0.25 + curl * 2.8 - flow);
    float thread = 1.0 - smoothstep(0.015, 0.19, abs(billow - 0.52));
    float edge = 4.0 * density * (1.0 - density);
    float opacity = smoothstep(0.025, 0.99, density + edge * (billow - 0.5) * 0.32);
    vec3 ash = mix(vec3(0.010, 0.013, 0.019), vec3(0.031, 0.038, 0.049), curl.x * billow);
    ash += vec3(0.025, 0.030, 0.034) * thread * (0.25 + 0.75 * edge);
    o_color = vec4(ash, opacity);
}
