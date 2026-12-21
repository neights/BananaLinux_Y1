/*
 * libbanana-glrot.so: LD_PRELOAD shim that redirects default framebuffer (0)
 * calls to SDL2 KMSDRM's active rotation proxy FBO when SDL_KMSDRM_ROTATE is
 * active. Loaded only by run-port on single-panel rotated boards (ROY01C).
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <pthread.h>
#include <stddef.h>
#include <string.h>

#ifndef GL_FRAMEBUFFER_BINDING
#define GL_FRAMEBUFFER_BINDING 0x8CA6
#endif
#ifndef GL_READ_FRAMEBUFFER_BINDING
#define GL_READ_FRAMEBUFFER_BINDING 0x8CAA
#endif

typedef unsigned int (*kmsdrm_get_fbo_fn)(void);
typedef void (*gl_bind_framebuffer_fn)(unsigned int target, unsigned int framebuffer);
typedef void (*gl_get_integerv_fn)(unsigned int pname, int *params);
typedef void *(*egl_get_proc_address_fn)(const char *procname);

static kmsdrm_get_fbo_fn p_get_fbo = NULL;
static gl_bind_framebuffer_fn p_real_bind_fb = NULL;
static gl_bind_framebuffer_fn p_real_bind_fb_oes = NULL;
static gl_get_integerv_fn p_real_get_intv = NULL;
static egl_get_proc_address_fn p_real_egl_gpa = NULL;
static pthread_mutex_t resolve_mu = PTHREAD_MUTEX_INITIALIZER;

static egl_get_proc_address_fn get_real_egl_gpa(void)
{
    if (!p_real_egl_gpa) {
        pthread_mutex_lock(&resolve_mu);
        if (!p_real_egl_gpa) {
            void *fn = dlsym(RTLD_NEXT, "eglGetProcAddress");
            if (!fn) {
                void *h = dlopen("libEGL.so.1", RTLD_LAZY | RTLD_NOLOAD);
                if (h) fn = dlsym(h, "eglGetProcAddress");
            }
            p_real_egl_gpa = (egl_get_proc_address_fn)fn;
        }
        pthread_mutex_unlock(&resolve_mu);
    }
    return p_real_egl_gpa;
}

static unsigned int active_rotate_fbo(void)
{
    if (!p_get_fbo) {
        void *fn = dlsym(RTLD_DEFAULT, "SDL_KMSDRM_GetActiveRotateFBO");
        if (!fn) {
            void *h = dlopen("libSDL2-2.0.so.0", RTLD_LAZY | RTLD_NOLOAD);
            if (h) fn = dlsym(h, "SDL_KMSDRM_GetActiveRotateFBO");
        }
        if (fn) {
            p_get_fbo = (kmsdrm_get_fbo_fn)fn;
        }
    }
    return p_get_fbo ? p_get_fbo() : 0u;
}

static void *resolve_gl_sym(const char *name)
{
    void *fn = dlsym(RTLD_NEXT, name);
    if (!fn) {
        void *h = dlopen("libGLESv2.so.2", RTLD_LAZY | RTLD_NOLOAD);
        if (h) fn = dlsym(h, name);
    }
    if (!fn) {
        egl_get_proc_address_fn egpa = get_real_egl_gpa();
        if (egpa) fn = egpa(name);
    }
    return fn;
}

void glBindFramebuffer(unsigned int target, unsigned int framebuffer)
{
    if (!p_real_bind_fb) {
        p_real_bind_fb = (gl_bind_framebuffer_fn)resolve_gl_sym("glBindFramebuffer");
    }
    if (!p_real_bind_fb) {
        return;
    }
    if (framebuffer == 0u) {
        unsigned int fbo = active_rotate_fbo();
        if (fbo != 0u) framebuffer = fbo;
    }
    p_real_bind_fb(target, framebuffer);
}

void glBindFramebufferOES(unsigned int target, unsigned int framebuffer)
{
    if (!p_real_bind_fb_oes) {
        p_real_bind_fb_oes = (gl_bind_framebuffer_fn)resolve_gl_sym("glBindFramebufferOES");
        if (!p_real_bind_fb_oes) {
            p_real_bind_fb_oes = (gl_bind_framebuffer_fn)resolve_gl_sym("glBindFramebuffer");
        }
    }
    if (!p_real_bind_fb_oes) {
        return;
    }
    if (framebuffer == 0u) {
        unsigned int fbo = active_rotate_fbo();
        if (fbo != 0u) framebuffer = fbo;
    }
    p_real_bind_fb_oes(target, framebuffer);
}

void glGetIntegerv(unsigned int pname, int *params)
{
    if (!p_real_get_intv) {
        p_real_get_intv = (gl_get_integerv_fn)resolve_gl_sym("glGetIntegerv");
    }
    if (!p_real_get_intv) {
        return;
    }
    p_real_get_intv(pname, params);
    if (params && (pname == GL_FRAMEBUFFER_BINDING || pname == GL_READ_FRAMEBUFFER_BINDING)) {
        unsigned int fbo = active_rotate_fbo();
        if (fbo != 0u && (unsigned int)(*params) == fbo) {
            *params = 0;
        }
    }
}

void *eglGetProcAddress(const char *procname)
{
    egl_get_proc_address_fn egpa = get_real_egl_gpa();
    if (procname) {
        /* Only intercept if SDL_KMSDRM_GetActiveRotateFBO exists (loaded) or cache wrappers safely:
           Wait: our wrappers delegate transparently to real symbols even when FBO == 0! */
        if (strcmp(procname, "glBindFramebuffer") == 0) {
            if (!p_real_bind_fb && egpa) {
                void *r = egpa(procname);
                if (r && r != (void *)glBindFramebuffer) p_real_bind_fb = (gl_bind_framebuffer_fn)r;
            }
            return (void *)glBindFramebuffer;
        }
        if (strcmp(procname, "glBindFramebufferOES") == 0) {
            if (!p_real_bind_fb_oes && egpa) {
                void *r = egpa(procname);
                if (r && r != (void *)glBindFramebufferOES) p_real_bind_fb_oes = (gl_bind_framebuffer_fn)r;
            }
            return (void *)glBindFramebufferOES;
        }
        if (strcmp(procname, "glGetIntegerv") == 0) {
            if (!p_real_get_intv && egpa) {
                void *r = egpa(procname);
                if (r && r != (void *)glGetIntegerv) p_real_get_intv = (gl_get_integerv_fn)r;
            }
            return (void *)glGetIntegerv;
        }
    }
    return egpa ? egpa(procname) : NULL;
}
