// Windows fallback for the native hooks the Blood core calls.
// Browsers invoke the registered URL protocol as `orca-bridge.exe "<bambustudio://...>"`.

#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stddef.h>
#include <stdlib.h>

int orca_bridge_run_app(void) {
    return 0;
}

int orca_bridge_claim(const unsigned char *ptr, size_t len) {
    (void)ptr;
    (void)len;
    return 0;
}

void orca_bridge_alert(const unsigned char *ptr, size_t len) {
    int count = MultiByteToWideChar(CP_UTF8, 0, (const char *)ptr, (int)len, NULL, 0);
    if (count <= 0) return;
    wchar_t *message = (wchar_t *)malloc(((size_t)count + 1u) * sizeof(wchar_t));
    if (!message) return;
    MultiByteToWideChar(CP_UTF8, 0, (const char *)ptr, (int)len, message, count);
    message[count] = L'\0';
    MessageBoxW(NULL, message, L"OrcaBridge", MB_OK | MB_ICONERROR | MB_SETFOREGROUND | MB_TOPMOST);
    free(message);
}
