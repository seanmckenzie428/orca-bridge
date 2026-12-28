// Linux/other Unix fallback for the tiny native hooks the Blood core calls.
// URL-protocol launches pass the URL as argv[1]; there is no AppKit event loop to run.

#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

int orca_bridge_run_app(void) {
    return 0;
}

int orca_bridge_claim(const unsigned char *ptr, size_t len) {
    (void)ptr;
    (void)len;
    return 0;
}

void orca_bridge_alert(const unsigned char *ptr, size_t len) {
    char *message = (char *)malloc(len + 1u);
    if (!message) return;
    memcpy(message, ptr, len);
    message[len] = '\0';

    pid_t pid = fork();
    if (pid == 0) {
        execlp("zenity", "zenity", "--error", "--no-wrap", "--title", "OrcaBridge", "--text", message, (char *)NULL);
        execlp("kdialog", "kdialog", "--title", "OrcaBridge", "--error", message, (char *)NULL);
        _exit(127);
    }
    if (pid > 0) {
        int status = 0;
        if (waitpid(pid, &status, 0) > 0 && WIFEXITED(status) && WEXITSTATUS(status) == 127) {
            fprintf(stderr, "OrcaBridge: %s\n", message);
        }
    } else {
        fprintf(stderr, "OrcaBridge: %s\n", message);
    }
    free(message);
}
