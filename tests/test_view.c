#include "engine/eng_render.h"

#include <assert.h>
#include <math.h>

static bool close_to(float a, float b) {
    return fabsf(a-b) < .001f;
}

int main(void) {
    eng_camera_t c = {.pos={22,22,22}, .fov_y_deg=60, .z_near=.08f, .z_far=500};
    c.rot = eng_quat_from_euler_deg(eng_v3(-35.26439f, 45, 0));
    eng_vec3_t p;
    eng_vec2_t screen;
    float scale;
    assert(!eng_camera_ground(&c, 1, 0, 0, 0, &p));
    assert(!eng_camera_project(&c, 1, eng_v3(0,0,0), &screen, &scale));
    eng_mat4_t wide = eng_camera_projection(&c, 16.0f/9.0f);
    eng_mat4_t portrait = eng_camera_projection(&c, .5f);
    assert(close_to(wide.m[15], 0) && portrait.m[5] < wide.m[5]);
    c.orthographic_height = 34.0f;
    eng_mat4_t iso = eng_camera_projection(&c, 16.0f/9.0f);
    assert(close_to(iso.m[15], 1) && close_to(iso.m[5], 2.0f/34.0f));
    assert(close_to(iso.m[0], iso.m[5]*9.0f/16.0f));
    eng_mat4_t narrow = eng_camera_projection(&c, .5f);
    assert(close_to(narrow.m[0], 2.0f / (34*.7f)));
    assert(eng_camera_ground(&c, 16.0f/9.0f, 0, 0, 0, &p));
    assert(close_to(p.x, 0) && close_to(p.z, 0));
    assert(eng_camera_ground(&c, 16.0f/9.0f, .5f, 0, 0, &p));
    assert(p.x > 0 && p.z < 0 && close_to(p.y, 0));
    assert(eng_camera_project(&c, 16.0f/9.0f, p, &screen, &scale));
    assert(close_to(screen.x, .5f) && close_to(screen.y, 0) && close_to(scale, iso.m[5]));
    assert(eng_camera_ground(&c, .5f, -.3f, .7f, 4, &p));
    assert(close_to(p.y, 4) && eng_camera_project(&c, .5f, p, &screen, &scale));
    assert(close_to(screen.x, -.3f) && close_to(screen.y, .7f) && close_to(scale, narrow.m[5]));
    assert(!eng_camera_project(&c, 1, c.pos, &screen, &scale));
    assert(!eng_camera_ground(&c, 1, 0, 0, 100, &p));
    c.rot = eng_quat_identity();
    assert(!eng_camera_ground(&c, 1, 0, 0, 0, &p));
    c.z_near = 0;
    c.z_far = 0;
    eng_mat4_t fallback = eng_camera_projection(&c, 16.0f/9.0f);
    assert(close_to(fallback.m[10], iso.m[10]));
}
