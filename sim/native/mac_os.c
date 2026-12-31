// What `k.Sys` asks of macOS and cannot ask for directly: calls with variable arguments, which take
// them on the stack there and in registers everywhere else, calls of Mach, and calls whose structs or
// symbols differ between versions of the system. Only libSystem, no framework: a process that has
// touched one of those may not go on after `fork`. See `src/kernel.blood`.
#ifdef __APPLE__

#ifndef _DARWIN_C_SOURCE
#define _DARWIN_C_SOURCE 1
#endif

#include <dirent.h>
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <libproc.h>
#include <limits.h>
#include <poll.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

#include <libkern/OSCacheControl.h>
#include <mach-o/dyld.h>
#include <mach/mach.h>
#include <mach/mach_time.h>
#include <mach/mach_vm.h>
#include <malloc/malloc.h>
#include <sys/event.h>
#include <sys/mman.h>
#include <sys/proc_info.h>
#include <sys/resource.h>
#include <sys/select.h>
#include <sys/socket.h>
#include <sys/sysctl.h>
#include <sys/time.h>
#include <sys/types.h>
#include <sys/un.h>

#ifndef LOCAL_PEERTOKEN
#define LOCAL_PEERTOKEN 0x006
#endif
#ifndef VM_FLAGS_4GB_CHUNK
#define VM_FLAGS_4GB_CHUNK 0x0004
#endif
#ifndef VM_PAGE_QUERY_PAGE_COPIED
#define VM_PAGE_QUERY_PAGE_COPIED 0x20
#endif

// Pages of arm64 Macs.
#define PAGE_BYTES 16384ull

// ---- files ----

int bloody_mac_open(const char *path, int flags, int mode) { return open(path, flags, mode); }

// For files that are only watched: it does not keep their volume from being ejected.
int bloody_mac_open_evtonly(const char *path) { return open(path, O_EVTONLY | O_CLOEXEC); }

int bloody_mac_fcntl(int fd, int command, int64_t argument) { return fcntl(fd, command, (long)argument); }

int bloody_mac_snprintf_f64(char *to, uint64_t cap, const char *fmt, double v) {
    return snprintf(to, (size_t)cap, fmt, v);
}

// The names in a folder, each with a NUL behind it. Gives how many bytes that is, -1 if the folder
// cannot be read and -2 if `cap` is too small.
int64_t bloody_mac_readdir(const char *path, char *buf, uint64_t cap) {
    DIR *dir = opendir(path);
    if (dir == NULL) return -1;
    uint64_t used = 0;
    int64_t result = 0;
    for (;;) {
        errno = 0;
        struct dirent *entry = readdir(dir);
        if (entry == NULL) {
            if (errno != 0) result = -1;
            break;
        }
        if (strcmp(entry->d_name, ".") == 0 || strcmp(entry->d_name, "..") == 0) continue;
        size_t bytes = strlen(entry->d_name) + 1;
        if (bytes > cap - used) {
            result = -2;
            break;
        }
        memcpy(buf + used, entry->d_name, bytes);
        used += bytes;
    }
    closedir(dir);
    return result < 0 ? result : (int64_t)used;
}

// The path of the running program with a NUL behind it. Gives its length without that, or -1.
int64_t bloody_mac_exe_path(char *buf, uint64_t cap) {
    char raw[PATH_MAX];
    char real[PATH_MAX];
    uint32_t room = sizeof raw;
    if (_NSGetExecutablePath(raw, &room) != 0 || realpath(raw, real) == NULL) return -1;
    size_t length = strlen(real);
    if (length + 1 > cap) return -1;
    memcpy(buf, real, length + 1);
    return (int64_t)length;
}

// ---- memory ----

// The maximum has to include "execute", or a later `mprotect` for generated code or a segment of an
// image is refused. With chunks of 4 GB instead of 128 MB, large ranges are few entries in the map.
static uint64_t reserve(uint64_t at, uint64_t bytes, vm_prot_t now) {
    mach_vm_address_t addr = at;
    kern_return_t kr = mach_vm_map(mach_task_self(), &addr, bytes, 0,
                                   VM_FLAGS_FIXED | VM_FLAGS_OVERWRITE | VM_FLAGS_4GB_CHUNK,
                                   MEMORY_OBJECT_NULL, 0, FALSE, now,
                                   VM_PROT_READ | VM_PROT_WRITE | VM_PROT_EXECUTE, VM_INHERIT_COPY);
    return kr == KERN_SUCCESS ? addr : UINT64_MAX;
}

uint64_t bloody_mac_reserve(uint64_t at, uint64_t bytes) { return reserve(at, bytes, VM_PROT_READ | VM_PROT_WRITE); }

uint64_t bloody_mac_reserve_none(uint64_t at, uint64_t bytes) { return reserve(at, bytes, VM_PROT_NONE); }

// `MADV_DONTNEED` leaves the old bytes here, so whole pages become zero by being mapped again.
int bloody_mac_empty(uint64_t at, uint64_t bytes) {
    void *got = mmap((void *)(uintptr_t)at, (size_t)bytes, PROT_READ | PROT_WRITE,
                     MAP_PRIVATE | MAP_ANON | MAP_FIXED, -1, 0);
    return got == MAP_FAILED ? -1 : 0;
}

void bloody_mac_icache_invalidate(uint64_t at, uint64_t bytes) {
    sys_icache_invalidate((void *)(uintptr_t)at, (size_t)bytes);
}

// The same pages a second time, at `dst`, in place of whatever is there.
int bloody_mac_vm_remap_alias(uint64_t dst, uint64_t src, uint64_t len) {
    mach_vm_address_t d = dst;
    vm_prot_t cur = VM_PROT_NONE;
    vm_prot_t max = VM_PROT_NONE;
    kern_return_t kr = mach_vm_remap(mach_task_self(), &d, len, 0, VM_FLAGS_FIXED | VM_FLAGS_OVERWRITE,
                                     mach_task_self(), src, FALSE, &cur, &max, VM_INHERIT_SHARE);
    return kr == KERN_SUCCESS && d == dst ? 0 : -1;
}

// Copies memory that may not be there. Gives how many bytes it copied, or -1.
int64_t bloody_mac_vm_read(uint64_t src, uint64_t dst, uint64_t len) {
    mach_vm_size_t got = 0;
    kern_return_t kr = mach_vm_read_overwrite(mach_task_self(), src, len, dst, &got);
    return kr == KERN_SUCCESS ? (int64_t)got : -1;
}

// How much of a range this process has copies of its own of.
uint64_t bloody_mac_copied_kb(uint64_t from, uint64_t bytes) {
    enum { CHUNK_PAGES = 4096 };  // 64 MB
    int found[CHUNK_PAGES];
    uint64_t copied = 0;
    uint64_t at = from & ~(PAGE_BYTES - 1);
    uint64_t end = (from + bytes + PAGE_BYTES - 1) & ~(PAGE_BYTES - 1);
    while (at < end) {
        uint64_t step = end - at;
        if (step > CHUNK_PAGES * PAGE_BYTES) step = CHUNK_PAGES * PAGE_BYTES;
        mach_vm_size_t count = step / PAGE_BYTES;
        kern_return_t kr = mach_vm_page_range_query(mach_task_self(), at, step,
                                                    (mach_vm_address_t)(uintptr_t)found, &count);
        if (kr == KERN_SUCCESS) {
            for (mach_vm_size_t i = 0; i < count && i < CHUNK_PAGES; i++) {
                if (found[i] & VM_PAGE_QUERY_PAGE_COPIED) copied++;
            }
        }
        at += step;
    }
    return copied * (PAGE_BYTES / 1024);
}

void bloody_mac_malloc_trim(void) { (void)malloc_zone_pressure_relief(NULL, 0); }

// ---- the machine ----

int bloody_mac_proc_rusage(int pid, uint64_t *phys_kb, uint64_t *user_ns) {
    struct rusage_info_v4 info;
    memset(&info, 0, sizeof info);
    if (proc_pid_rusage(pid, RUSAGE_INFO_V4, (rusage_info_t *)&info) != 0) return -1;
    // Times are in ticks of the machine's clock, which on arm64 are not nanoseconds.
    mach_timebase_info_data_t base = {0, 0};
    if (mach_timebase_info(&base) != KERN_SUCCESS || base.denom == 0) return -1;
    *phys_kb = info.ri_phys_footprint / 1024;
    *user_ns = (uint64_t)((__uint128_t)info.ri_user_time * base.numer / base.denom);
    return 0;
}

uint64_t bloody_mac_sysctl_u64(const char *name) {
    uint64_t wide = 0;
    size_t size = sizeof wide;
    if (sysctlbyname(name, &wide, &size, NULL, 0) != 0) return 0;
    if (size == sizeof(uint32_t)) {
        uint32_t narrow;
        memcpy(&narrow, &wide, sizeof narrow);
        return narrow;
    }
    return size == sizeof wide ? wide : 0;
}

// How many processes this user has, or 0 if nobody says. Without a buffer the answer would be the room
// that the processes of all users need, and some more, so they have to be listed.
uint64_t bloody_mac_uid_procs(void) {
    uint32_t user = (uint32_t)getuid();
    int room = proc_listpids(PROC_UID_ONLY, user, NULL, 0);
    if (room <= 0) return 0;
    pid_t *all = malloc((size_t)room);
    if (all == NULL) return 0;
    int bytes = proc_listpids(PROC_UID_ONLY, user, all, room);
    free(all);
    return bytes > 0 ? (uint64_t)bytes / sizeof(pid_t) : 0;
}

int bloody_mac_host_mem_kb(uint64_t *avail_kb, uint64_t *total_kb) {
    uint64_t total = bloody_mac_sysctl_u64("hw.memsize");
    if (total == 0) return -1;
    vm_statistics64_data_t info;
    memset(&info, 0, sizeof info);
    mach_msg_type_number_t count = HOST_VM_INFO64_COUNT;
    vm_size_t page = 0;
    mach_port_t host = mach_host_self();
    kern_return_t kr = host_page_size(host, &page);
    if (kr == KERN_SUCCESS) kr = host_statistics64(host, HOST_VM_INFO64, (host_info64_t)&info, &count);
    mach_port_deallocate(mach_task_self(), host);
    if (kr != KERN_SUCCESS) return -1;
    // The speculative pages are in `free_count` already.
    uint64_t pages = (uint64_t)info.free_count + info.inactive_count + info.purgeable_count;
    uint64_t avail = pages * page / 1024;
    *total_kb = total / 1024;
    *avail_kb = avail < *total_kb ? avail : *total_kb;
    return 0;
}

int bloody_mac_getrandom(void *buf, uint64_t len) {
    arc4random_buf(buf, (size_t)len);
    return (int)len;
}

// ---- descriptors ----

int bloody_mac_set_fd_flags(int fd, int nonblock, int cloexec) {
    int status = fcntl(fd, F_GETFL);
    int own = fcntl(fd, F_GETFD);
    if (status < 0 || own < 0) return -1;
    status = nonblock ? status | O_NONBLOCK : status & ~O_NONBLOCK;
    own = cloexec ? own | FD_CLOEXEC : own & ~FD_CLOEXEC;
    return fcntl(fd, F_SETFL, status) < 0 || fcntl(fd, F_SETFD, own) < 0 ? -1 : 0;
}

// There is no `MSG_NOSIGNAL`: sockets are told once.
int bloody_mac_set_nosigpipe(int fd) {
    int one = 1;
    return setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, sizeof one);
}

int bloody_mac_socketpair(int *out_pair) {
    if (socketpair(AF_UNIX, SOCK_STREAM, 0, out_pair) != 0) return -1;
    for (int i = 0; i < 2; i++) {
        if (fcntl(out_pair[i], F_SETFD, FD_CLOEXEC) < 0 || bloody_mac_set_nosigpipe(out_pair[i]) != 0) {
            close(out_pair[0]);
            close(out_pair[1]);
            return -1;
        }
    }
    return 0;
}

void bloody_mac_close_from(int min_fd) {
    int bytes = proc_pidinfo(getpid(), PROC_PIDLISTFDS, 0, NULL, 0);
    if (bytes > 0) {
        // Room for some more, should there be any by the second call.
        bytes += 64 * (int)sizeof(struct proc_fdinfo);
        struct proc_fdinfo *all = malloc((size_t)bytes);
        if (all != NULL) {
            int got = proc_pidinfo(getpid(), PROC_PIDLISTFDS, 0, all, bytes);
            for (int i = 0; i < got / (int)sizeof(struct proc_fdinfo); i++) {
                if (all[i].proc_fd >= min_fd) close(all[i].proc_fd);
            }
            free(all);
            if (got > 0) return;
        }
    }
    for (int fd = min_fd; fd < getdtablesize(); fd++) close(fd);
}

// Who is at the other end of a local connection. The token names that very process, also after its
// number went to another one.
int bloody_mac_peer_info(int fd, int *pid_out, uint32_t *uid_out, uint8_t token_out[32]) {
    pid_t pid = 0;
    socklen_t size = sizeof pid;
    if (getsockopt(fd, SOL_LOCAL, LOCAL_PEERPID, &pid, &size) != 0) return -1;
    uid_t uid = 0;
    gid_t gid = 0;
    if (getpeereid(fd, &uid, &gid) != 0) return -1;
    audit_token_t token;
    _Static_assert(sizeof token == 32, "an audit token has 32 bytes");
    size = sizeof token;
    if (getsockopt(fd, SOL_LOCAL, LOCAL_PEERTOKEN, &token, &size) != 0 || size != sizeof token) return -1;
    *pid_out = pid;
    *uid_out = uid;
    memcpy(token_out, &token, sizeof token);
    return 0;
}

// ---- waiting ----

// Below zero waits for as long as it takes.
int bloody_mac_kevent_wait(int kq, const void *changelist, int nchanges, void *eventlist, int nevents,
                           int64_t timeout_ns) {
    struct timespec time = {0, 0};
    if (timeout_ns >= 0) {
        time.tv_sec = (time_t)(timeout_ns / 1000000000);
        time.tv_nsec = (long)(timeout_ns % 1000000000);
    }
    return kevent(kq, (const struct kevent *)changelist, nchanges, (struct kevent *)eventlist, nevents,
                  timeout_ns < 0 ? NULL : &time);
}

// Waits until there is something to read, or the other end is gone: above zero then, 0 if the time is
// over, below zero for an error.
int bloody_mac_pselect_read(int fd, int64_t timeout_ns) {
    if (fd < 0) {
        errno = EBADF;
        return -1;
    }
    if (fd >= FD_SETSIZE) {
        // Such a number has no bit in a set. This one counts milliseconds: rather too long than busy.
        struct pollfd one = {fd, POLLIN, 0};
        int64_t ms = timeout_ns < 0 ? -1 : timeout_ns / 1000000 + (timeout_ns % 1000000 != 0);
        return poll(&one, 1, ms > INT_MAX ? INT_MAX : (int)ms);
    }
    struct timespec time = {0, 0};
    if (timeout_ns >= 0) {
        time.tv_sec = (time_t)(timeout_ns / 1000000000);
        time.tv_nsec = (long)(timeout_ns % 1000000000);
    }
    fd_set set;
    FD_ZERO(&set);
    FD_SET(fd, &set);
    return pselect(fd + 1, &set, NULL, NULL, timeout_ns < 0 ? NULL : &time, NULL);
}

// `os_sync_wait_on_address` came with macOS 14.4; what it is made of is older, but private. Both are
// looked up, so that this links with every SDK.
#define SYNC_SHARED 1u                 // OS_SYNC_WAIT_ON_ADDRESS_SHARED, OS_SYNC_WAKE_BY_ADDRESS_SHARED
#define ULOCK_COMPARE_AND_WAIT_SHARED 3u
#define ULOCK_WAKE_ALL 0x100u

typedef int (*sync_wait_fn)(void *, uint64_t, size_t, uint32_t);
typedef int (*sync_wake_fn)(void *, size_t, uint32_t);
typedef int (*ulock_wait_fn)(uint32_t, void *, uint64_t, uint32_t);
typedef int (*ulock_wake_fn)(uint32_t, void *, uint64_t);

// Sleeps while the word at `addr`, which other processes may share, is `val`. May wake for no reason.
int bloody_mac_futex_wait(uint64_t addr, uint32_t val) {
    void *at = (void *)(uintptr_t)addr;
    sync_wait_fn wait = (sync_wait_fn)dlsym(RTLD_DEFAULT, "os_sync_wait_on_address");
    if (wait != NULL) return wait(at, val, sizeof val, SYNC_SHARED) < 0 ? -1 : 0;
    ulock_wait_fn old = (ulock_wait_fn)dlsym(RTLD_DEFAULT, "__ulock_wait");
    if (old != NULL) return old(ULOCK_COMPARE_AND_WAIT_SHARED, at, val, 0) < 0 ? -1 : 0;
    // Callers look at the word again anyway.
    usleep(1000);
    return 0;
}

int bloody_mac_futex_wake_all(uint64_t addr) {
    void *at = (void *)(uintptr_t)addr;
    int got = 0;
    sync_wake_fn wake = (sync_wake_fn)dlsym(RTLD_DEFAULT, "os_sync_wake_by_address_all");
    if (wake != NULL) {
        got = wake(at, sizeof(uint32_t), SYNC_SHARED);
    } else {
        ulock_wake_fn old = (ulock_wake_fn)dlsym(RTLD_DEFAULT, "__ulock_wake");
        if (old != NULL) got = old(ULOCK_COMPARE_AND_WAIT_SHARED | ULOCK_WAKE_ALL, at, 0);
    }
    // That nobody waits is no error.
    return got < 0 && errno != ENOENT ? -1 : 0;
}

// ---- processes and signals ----

typedef int (*signal_token_fn)(audit_token_t *, int);

int bloody_mac_kill_token(const uint8_t token[32], int sig) {
    audit_token_t who;
    memcpy(&who, token, sizeof who);
    signal_token_fn send = (signal_token_fn)dlsym(RTLD_DEFAULT, "proc_signal_with_audittoken");
    if (send != NULL) return send(&who, sig) == 0 ? 0 : -1;
    // `audit_token_to_pid`, which is in a library of its own. Numbers up to 0 mean whole groups.
    pid_t pid = (pid_t)who.val[5];
    return pid > 0 ? kill(pid, sig) : -1;
}

static void parent_is_gone(int sig) {
    (void)sig;
    _exit(0);
}

// Ends this process when the last writing end of the pipe `read_fd` is closed, even while the app
// spins and never looks. Nobody may ever write to that pipe, and this process has to have closed its
// own copy of the writing end.
int bloody_mac_arm_lifeline(int read_fd) {
    struct sigaction act;
    memset(&act, 0, sizeof act);
    act.sa_handler = parent_is_gone;
    sigemptyset(&act.sa_mask);
    if (sigaction(SIGIO, &act, NULL) != 0) return -1;
    sigset_t set;
    sigemptyset(&set);
    sigaddset(&set, SIGIO);
    if (sigprocmask(SIG_UNBLOCK, &set, NULL) != 0) return -1;
    if (fcntl(read_fd, F_SETOWN, -getpgrp()) < 0) return -1;
    int flags = fcntl(read_fd, F_GETFL);
    if (flags < 0 || fcntl(read_fd, F_SETFL, flags | O_ASYNC | O_NONBLOCK) < 0) return -1;
    // It may have happened before there was anybody to tell.
    struct pollfd one = {read_fd, POLLIN, 0};
    if (poll(&one, 1, 0) > 0) _exit(0);
    return 0;
}

int bloody_mac_set_nocldwait(void) {
    struct sigaction act;
    memset(&act, 0, sizeof act);
    act.sa_handler = SIG_DFL;
    sigemptyset(&act.sa_mask);
    act.sa_flags = SA_NOCLDWAIT;
    return sigaction(SIGCHLD, &act, NULL);
}

// What macOS calls the quality of service of a thread: that of what somebody interacts with, or the usual one.
extern int pthread_set_qos_class_self_np(unsigned int qos, int less);
void bloody_mac_come_first(int on) { (void)pthread_set_qos_class_self_np(on ? 0x21 : 0x15, 0); }

void bloody_mac_die_trap(void) { (void)raise(SIGABRT); }

// Whether somebody has a handler for what `bloody_mac_die_trap` does.
int bloody_mac_catches_abort(void) {
    struct sigaction act;
    if (sigaction(SIGABRT, NULL, &act) != 0) return 0;
    return (act.sa_flags & SA_SIGINFO) != 0 || (act.sa_handler != SIG_DFL && act.sa_handler != SIG_IGN);
}

#else
typedef int bloody_mac_only_on_macos;
#endif
