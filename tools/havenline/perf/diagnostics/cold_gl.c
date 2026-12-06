// Linux/X11 software-GL diagnostic only. Count elapsed time inside driver
// calls. No GL state queries, forced synchronization, or trace of call data.
#define _GNU_SOURCE
#include <fcntl.h>
#include <link.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>

enum category { COMPILE, LINK, UPLOAD, CATEGORIES };
struct counters { uint64_t ns, calls; };
static struct counters *totals;

unsigned int la_version(unsigned int version) {
    const char *path = getenv("COLD_GL_COUNTERS");
    if (!path || version < LAV_CURRENT) return 0;
    int fd = open(path, O_RDWR | O_CLOEXEC);
    if (fd < 0) return 0;
    void *p = mmap(NULL, sizeof(*totals) * CATEGORIES, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    close(fd);
    if (p == MAP_FAILED) return 0;
    totals = p;
    return LAV_CURRENT;
}

unsigned int la_objopen(struct link_map *map, Lmid_t ns, uintptr_t *cookie) {
    (void)map; (void)ns; (void)cookie;
    return LA_FLG_BINDFROM | LA_FLG_BINDTO;
}

static uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000 + ts.tv_nsec;
}

static void account(enum category category, uint64_t start) {
    __atomic_fetch_add(&totals[category].ns, now_ns() - start, __ATOMIC_RELAXED);
    __atomic_fetch_add(&totals[category].calls, 1, __ATOMIC_RELAXED);
}

// GetShaderiv and GetProgramiv include any driver wait for completion.
#define WRAP(name, group, signature, args) \
    static void (*real_##name) signature; \
    static void timed_##name signature { \
        uint64_t start = now_ns(); real_##name args; account(group, start); \
    }
WRAP(glCompileShader, COMPILE, (unsigned s), (s))
WRAP(glGetShaderiv, COMPILE, (unsigned s, unsigned key, int *v), (s,key,v))
WRAP(glLinkProgram, LINK, (unsigned p), (p))
WRAP(glGetProgramiv, LINK, (unsigned p, unsigned key, int *v), (p,key,v))
WRAP(glTexImage2D, UPLOAD,
     (unsigned t,int l,int i,int w,int h,int b,unsigned f,unsigned ty,const void *p),
     (t,l,i,w,h,b,f,ty,p))
WRAP(glTexSubImage2D, UPLOAD,
     (unsigned t,int l,int x,int y,int w,int h,unsigned f,unsigned ty,const void *p),
     (t,l,x,y,w,h,f,ty,p))
WRAP(glCompressedTexSubImage2D, UPLOAD,
     (unsigned t,int l,int x,int y,int w,int h,unsigned f,int size,const void *p),
     (t,l,x,y,w,h,f,size,p))

static void *observe(const char *name, void *original) {
    if (!original) return NULL;
#define ENTRY(fn) if (strcmp(name, #fn) == 0) { real_##fn = original; return timed_##fn; }
    ENTRY(glCompileShader)
    ENTRY(glGetShaderiv)
    ENTRY(glLinkProgram)
    ENTRY(glGetProgramiv)
    ENTRY(glTexImage2D)
    ENTRY(glTexSubImage2D)
    ENTRY(glCompressedTexSubImage2D)
    return original;
}

typedef void *(*resolver)(const unsigned char *);
static resolver real_glx, real_glx_arb;
static void *glx(const unsigned char *name) { return observe((const char *)name, real_glx(name)); }
static void *glx_arb(const unsigned char *name) { return observe((const char *)name, real_glx_arb(name)); }

uintptr_t la_symbind64(Elf64_Sym *s, unsigned int index, uintptr_t *from, uintptr_t *to,
                       unsigned int *flags, const char *name) {
    (void)index; (void)from; (void)to;
    // Only intercept explicit symbol lookups by the application's GL loader.
    if (!(*flags & LA_SYMB_DLSYM)) return s->st_value;
    if (strcmp(name,"glXGetProcAddress") == 0) { real_glx = (resolver)s->st_value; return (uintptr_t)glx; }
    if (strcmp(name,"glXGetProcAddressARB") == 0) { real_glx_arb = (resolver)s->st_value; return (uintptr_t)glx_arb; }
    return (uintptr_t)observe(name, (void *)s->st_value);
}
