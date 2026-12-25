#include <errno.h>
#include <limits.h>
#include <pthread.h>
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/syscall.h>
#include <unistd.h>

char *program_invocation_name = NULL;
char *program_invocation_short_name = NULL;
static char g_prog_storage[PATH_MAX];

__attribute__((constructor))
static void oc_compat_init(void) {
  const char *p = getenv("OC_PROGRAM_NAME");
  if (!p || !*p) p = "unknown";
  snprintf(g_prog_storage, sizeof g_prog_storage, "%s", p);
  program_invocation_name = g_prog_storage;
  const char *slash = strrchr(g_prog_storage, '/');
  program_invocation_short_name = slash ? (char *)(slash + 1) : g_prog_storage;
}

const char *gnu_get_libc_version(void) { return "2.39"; }

int pthread_cancel(long thread) {
  pthread_t t = (pthread_t)thread;
  (void)t;
  return ENOSYS;
}

int pthread_setcancelstate(int state, int *oldstate) {
  (void)state;
  if (oldstate) *oldstate = 0;
  return ENOSYS;
}

int pthread_setcanceltype(int type, int *oldtype) {
  (void)type;
  if (oldtype) *oldtype = 0;
  return ENOSYS;
}

void pthread_testcancel(void) {}

/* bionic libc exports sync_file_range on arm64 API >= 26. Provide a syscall fallback only if
 * the linker does not provide it. */
int sync_file_range(int fd, long offset, long nbytes, unsigned int flags) {
#ifdef SYS_sync_file_range
  return (int)syscall(SYS_sync_file_range, fd, (off_t)offset, (off_t)nbytes, flags);
#else
  (void)fd; (void)offset; (void)nbytes; (void)flags;
  errno = ENOSYS;
  return -1;
#endif
}
