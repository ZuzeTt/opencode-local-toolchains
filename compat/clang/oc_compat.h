#ifndef OC_CLANG_COMPAT_H
#define OC_CLANG_COMPAT_H
/*
 * Auto-included first by the OpenCode Local clang/cc wrapper.
 * Deliberately does NOT include any libc header: including <sys/cdefs.h> here would lock
 * __USE_GNU before the project source gets a chance to #define _GNU_SOURCE (breaking cpu_set_t,
 * sched_setaffinity, sync_file_range, ... in _GNU_SOURCE projects). All declarations below are
 * plain C compatible with bionic on aarch64/LP64.
 */
#ifdef __cplusplus
extern "C" {
#endif

#ifndef PTHREAD_CANCEL_ENABLE
#define PTHREAD_CANCEL_ENABLE 0
#define PTHREAD_CANCEL_DISABLE 1
#define PTHREAD_CANCEL_DEFERRED 0
#define PTHREAD_CANCEL_ASYNCHRONOUS 1
#endif

/* bionic's pthread_t on Android arm64 (LP64) is `long`. */
int pthread_cancel(long thread);
int pthread_setcancelstate(int state, int *oldstate);
int pthread_setcanceltype(int type, int *oldtype);
void pthread_testcancel(void);

extern char *program_invocation_name;
extern char *program_invocation_short_name;
const char *gnu_get_libc_version(void);

/* glibc/Linux sync_file_range (bionic declares it only under _GNU_SOURCE; API >= 26). */
int sync_file_range(int fd, long offset, long nbytes, unsigned int flags);

#ifdef __cplusplus
}
#endif
#endif
