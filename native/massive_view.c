#include "engine/eng_render.h"

#include <math.h>

static float ortho_half_height(const eng_camera_t *cam, float aspect) {
    return cam->orthographic_height * 0.5f * fmaxf(1.0f, 0.7f / aspect);
}

eng_mat4_t eng_camera_projection(const eng_camera_t *cam, float aspect) {
    float near_z = cam->z_near > 0.001f ? cam->z_near : 0.08f;
    float far_z = cam->z_far > 1.0f ? cam->z_far : 500.0f;
    if (cam->orthographic_height > 0.0f) {
        float half_height = ortho_half_height(cam, aspect);
        float half_width = half_height * aspect;
        return eng_mat4_ortho(-half_width, half_width, -half_height, half_height, near_z, far_z);
    }
    float fov = cam->fov_y_deg * ENG_DEG2RAD;
    if (aspect < 1.0f) {
        fov = 2.0f * atanf(tanf(fov * 0.5f) / fmaxf(aspect, 0.55f));
        fov = fminf(fov, 105.0f * ENG_DEG2RAD);
    }
    return eng_mat4_perspective(fov, aspect, near_z, far_z);
}

bool eng_camera_ground(const eng_camera_t *cam, float aspect, float nx, float ny,
                       float y, eng_vec3_t *point) {
    eng_vec3_t forward = eng_quat_rotate_v3(cam->rot, eng_v3(0, 0, -1));
    if (cam->orthographic_height <= 0.0f || fabsf(forward.y) < 1e-5f) return false;

    float half_height = ortho_half_height(cam, aspect);
    eng_vec3_t right = eng_quat_rotate_v3(cam->rot, eng_v3(1, 0, 0));
    eng_vec3_t up = eng_quat_rotate_v3(cam->rot, eng_v3(0, 1, 0));
    eng_vec3_t start = eng_v3_add(cam->pos, eng_v3_scale(right, nx * half_height * aspect));
    start = eng_v3_add(start, eng_v3_scale(up, ny * half_height));
    float length = (y - start.y) / forward.y;
    if (length < 0.0f) return false;
    *point = eng_v3_add(start, eng_v3_scale(forward, length));
    return true;
}

bool eng_camera_project(const eng_camera_t *cam, float aspect, eng_vec3_t point,
                        eng_vec2_t *ndc, float *vertical_scale) {
    if (cam->orthographic_height <= 0.0f) return false;
    eng_mat4_t projection = eng_camera_projection(cam, aspect);
    eng_vec3_t delta = eng_v3_sub(point, cam->pos);
    eng_vec3_t back = eng_quat_rotate_v3(cam->rot, eng_v3(0, 0, 1));
    float depth = projection.m[10] * eng_v3_dot(back, delta) + projection.m[14];
    if (fabsf(depth) > 1.0f) return false;

    eng_vec3_t right = eng_quat_rotate_v3(cam->rot, eng_v3(1, 0, 0));
    eng_vec3_t up = eng_quat_rotate_v3(cam->rot, eng_v3(0, 1, 0));
    ndc->x = projection.m[0] * eng_v3_dot(right, delta);
    ndc->y = projection.m[5] * eng_v3_dot(up, delta);
    *vertical_scale = projection.m[5];
    return true;
}
