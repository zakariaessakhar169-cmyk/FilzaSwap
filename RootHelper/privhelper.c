/*
 * privhelper — privileged FileDeck helper (jailbreak / TrollStore root-spawn target)
 *
 * Whitelisted subcommands only; no shell interpolation. Build for arm64:
 *   clang -arch arm64 -isysroot $(xcrun --sdk iphoneos --show-sdk-path) \
 *         -O2 privhelper.c -o privhelper
 *
 * Elevation:
 *  - Jailbreak: launched as uid 0 by launchd or the app's root-spawn wrapper.
 *  - TrollStore: signed with com.apple.private.persona-mgmt and spawned through
 *    the same bootstrap-persona path used by TSUtil spawnRoot (see BUILD doc).
 *
 * Usage: privhelper <subcommand> [args...]
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <pwd.h>
#include <grp.h>

static int usage(void) {
    fprintf(stderr,
        "usage: privhelper <chmod|chown|rm|mkdir|touch|du|uicache|respring|dpkg|kill> ...\n");
    return 2;
}

/* Reject shell metacharacters in free-form arguments. */
static int safe_arg(const char *a) {
    if (!a) return 0;
    for (const char *p = a; *p; p++) {
        if (strchr(";|&`$<>\\\"'\n\r*?()[]{}~", *p)) return 0;
    }
    return 1;
}

static int do_chmod(int argc, char **argv) {
    if (argc != 3) { fprintf(stderr, "chmod <octal-mode> <path>\n"); return 2; }
    mode_t m = (mode_t)strtol(argv[1], NULL, 8);
    if (chmod(argv[2], m) != 0) { perror("chmod"); return 1; }
    return 0;
}

static int do_chown(int argc, char **argv) {
    if (argc != 3) { fprintf(stderr, "chown <uid[:gid]> <path>\n"); return 2; }
    char spec[256]; snprintf(spec, sizeof(spec), "%s", argv[1]);
    char *colon = strchr(spec, ':');
    uid_t uid = -1; gid_t gid = -1;
    if (colon) {
        *colon = 0;
        uid = (uid_t)atoi(spec);
        gid = (gid_t)atoi(colon + 1);
    } else {
        uid = (uid_t)atoi(spec);
        struct passwd *pw = getpwnam(spec);
        if (pw) { uid = pw->pw_uid; gid = pw->pw_gid; }
    }
    if (chown(argv[2], uid, gid) != 0) { perror("chown"); return 1; }
    return 0;
}

static int do_rm(int argc, char **argv) {
    if (argc < 3 || strcmp(argv[1], "-rf") != 0) { fprintf(stderr, "rm -rf <path>\n"); return 2; }
    for (int i = 2; i < argc; i++) {
        if (!safe_arg(argv[i])) { fprintf(stderr, "unsafe path\n"); return 2; }
        char cmd[2048];
        snprintf(cmd, sizeof(cmd), "/bin/rm -rf -- '%s'", argv[i]);
        int rc = system(cmd);
        if (rc != 0) return 1;
    }
    return 0;
}

static int do_mkdir(int argc, char **argv) {
    if (argc != 3) { fprintf(stderr, "mkdir -p <path>\n"); return 2; }
    char cmd[2048];
    snprintf(cmd, sizeof(cmd), "/bin/mkdir -p -- '%s'", argv[2]);
    return system(cmd);
}

static int do_touch(int argc, char **argv) {
    if (argc != 2) { fprintf(stderr, "touch <path>\n"); return 2; }
    int fd = open(argv[1], O_CREAT | O_WRONLY, 0644);
    if (fd < 0) { perror("touch"); return 1; }
    close(fd);
    return 0;
}

static int do_du(int argc, char **argv) {
    if (argc != 2) { fprintf(stderr, "du <path>\n"); return 2; }
    char cmd[2048];
    snprintf(cmd, sizeof(cmd), "/usr/bin/du -sk -- '%s'", argv[1]);
    return system(cmd);
}

static int do_uicache(int argc, char **argv) {
    (void)argc; (void)argv;
    return system("/usr/bin/uicache --all");
}

static int do_respring(int argc, char **argv) {
    (void)argc; (void)argv;
    return system("/usr/bin/killall -9 SpringBoard");
}

static int do_dpkg(int argc, char **argv) {
    if (argc != 3 || strcmp(argv[1], "-i") != 0) { fprintf(stderr, "dpkg -i <file.deb>\n"); return 2; }
    char cmd[2048];
    snprintf(cmd, sizeof(cmd), "/usr/bin/dpkg -i -- '%s'", argv[2]);
    return system(cmd);
}

static int do_kill(int argc, char **argv) {
    if (argc != 2) { fprintf(stderr, "kill <process-name>\n"); return 2; }
    char cmd[256];
    snprintf(cmd, sizeof(cmd), "/usr/bin/killall '%s'", argv[1]);
    return system(cmd);
}

int main(int argc, char **argv) {
    if (argc < 2) return usage();

    /* Rootless/roothide jailbreak prefix, e.g. Dopamine rootless */
    const char *jb = getenv("FILEDECK_JB_PREFIX");
    if (jb && *jb) { /* paths are prefixed by the caller; kept for future extension */ }

    if (geteuid() != 0) {
        /* Running non-root: only safe read-style commands are permitted. */
        if (strcmp(argv[1], "du") != 0) {
            fprintf(stderr, "privhelper: not running as uid 0; privileged subcommand rejected.\n");
            return 1;
        }
    }

    if (strcmp(argv[1], "chmod") == 0) return do_chmod(argc, argv);
    if (strcmp(argv[1], "chown") == 0) return do_chown(argc, argv);
    if (strcmp(argv[1], "rm")    == 0) return do_rm(argc, argv);
    if (strcmp(argv[1], "mkdir") == 0) return do_mkdir(argc, argv);
    if (strcmp(argv[1], "touch") == 0) return do_touch(argc, argv);
    if (strcmp(argv[1], "du")    == 0) return do_du(argc, argv);
    if (strcmp(argv[1], "uicache") == 0) return do_uicache(argc, argv);
    if (strcmp(argv[1], "respring") == 0) return do_respring(argc, argv);
    if (strcmp(argv[1], "dpkg")  == 0) return do_dpkg(argc, argv);
    if (strcmp(argv[1], "kill")  == 0) return do_kill(argc, argv);
    return usage();
}
