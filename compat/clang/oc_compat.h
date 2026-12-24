#ifndef OC_CLANG_COMPAT_H
#define OC_CLANG_COMPAT_H
/* Auto-included by the OpenCode Local clang/cc wrapper on Android/bionic. */
#include <pthread.h>
#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

#ifndef PTHREAD_CANCEL_ENABLE
#define PTHREAD_CANCEL_ENABLE 0
#define PTHREAD_CANCEL_DISABLE 1
#define PTHREAD_CANCEL_DEFERRED 0
#define PTHREAD_CANCEL_ASYNCHRONOUS 1
#endif

int pthread_cancel(pthread_t thread);
int pthread_setcancelstate(int state, int *oldstate);
int pthread_setcanceltype(int type, int *oldtype);
void pthread_testcancel(void);

extern char *program_invocation_name;
extern char *program_invocation_short_name;
const char *gnu_get_libc_version(void);

#ifdef __cplusplus
}
#endif
#endif
