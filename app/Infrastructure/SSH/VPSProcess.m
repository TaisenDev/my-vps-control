#import "VPSProcess.h"
#import "VPSSSHError.h"
#import <spawn.h>
#import <sys/wait.h>
#import <poll.h>
#import <signal.h>
#import <fcntl.h>
#import <unistd.h>
#import <errno.h>
#import <string.h>
#import <stdlib.h>

extern char **environ;

static const NSUInteger VPSSSHMaximumOutput = 128 * 1024;
static void VPSCloseFD(int *fd) {
    if (*fd >= 0) { close(*fd); *fd = -1; }
}

static void VPSFreeStrings(char **strings) {
    if (!strings) return;
    for (NSUInteger index = 0; strings[index]; index++) free(strings[index]);
    free(strings);
}

static BOOL VPSAppendPipe(int fd, NSMutableData *buffer, BOOL *open) {
    char bytes[8192];
    for (NSUInteger batch = 0; batch < 4; batch++) {
        ssize_t count = read(fd, bytes, sizeof(bytes));
        if (count > 0) {
            if (buffer.length + (NSUInteger)count > VPSSSHMaximumOutput) return NO;
            [buffer appendBytes:bytes length:(NSUInteger)count];
            continue;
        }
        if (count == 0) *open = NO;
        else if (errno != EAGAIN && errno != EWOULDBLOCK && errno != EINTR) *open = NO;
        break;
    }
    return YES;
}

NSDictionary *VPSRunProcess(NSString *executable, NSArray *arguments, NSData *input, NSTimeInterval timeout, NSError **error) {
    if (input.length > 64 * 1024) {
        if (error) *error = VPSMakeError(1, @"La entrada de SSH supera el tamaño admitido.");
        return nil;
    }
    int outputPipe[2] = {-1, -1};
    int errorPipe[2] = {-1, -1};
    int inputPipe[2] = {-1, -1};
    if (pipe(outputPipe) != 0 || pipe(errorPipe) != 0 || (input.length && pipe(inputPipe) != 0)) {
        VPSCloseFD(&outputPipe[0]); VPSCloseFD(&outputPipe[1]);
        VPSCloseFD(&errorPipe[0]); VPSCloseFD(&errorPipe[1]);
        VPSCloseFD(&inputPipe[0]); VPSCloseFD(&inputPipe[1]);
        if (error) *error = VPSMakeError(errno, @"No se pudieron abrir los canales del cliente SSH.");
        return nil;
    }

    posix_spawn_file_actions_t actions;
    posix_spawn_file_actions_init(&actions);
    if (input.length) posix_spawn_file_actions_adddup2(&actions, inputPipe[0], STDIN_FILENO);
    else posix_spawn_file_actions_addopen(&actions, STDIN_FILENO, "/dev/null", O_RDONLY, 0);
    posix_spawn_file_actions_adddup2(&actions, outputPipe[1], STDOUT_FILENO);
    posix_spawn_file_actions_adddup2(&actions, errorPipe[1], STDERR_FILENO);
    posix_spawn_file_actions_addclose(&actions, outputPipe[0]);
    posix_spawn_file_actions_addclose(&actions, outputPipe[1]);
    posix_spawn_file_actions_addclose(&actions, errorPipe[0]);
    posix_spawn_file_actions_addclose(&actions, errorPipe[1]);
    if (input.length) { posix_spawn_file_actions_addclose(&actions, inputPipe[0]); posix_spawn_file_actions_addclose(&actions, inputPipe[1]); }

    NSMutableArray *allArguments = [NSMutableArray arrayWithObject:executable];
    if (arguments.count) [allArguments addObjectsFromArray:arguments];
    char **argv = calloc(allArguments.count + 1, sizeof(char *));
    BOOL allocationSucceeded = argv != NULL;
    for (NSUInteger index = 0; allocationSucceeded && index < allArguments.count; index++) {
        argv[index] = strdup([allArguments[index] UTF8String]);
        allocationSucceeded = argv[index] != NULL;
    }
    pid_t process = 0;
    int spawnError = allocationSucceeded ? posix_spawn(&process, executable.UTF8String, &actions, NULL, argv, environ) : ENOMEM;
    posix_spawn_file_actions_destroy(&actions);
    VPSFreeStrings(argv);
    VPSCloseFD(&outputPipe[1]);
    VPSCloseFD(&errorPipe[1]);
    if (input.length) VPSCloseFD(&inputPipe[0]);
    if (spawnError != 0) {
        VPSCloseFD(&outputPipe[0]); VPSCloseFD(&errorPipe[0]); VPSCloseFD(&inputPipe[1]);
        if (error) *error = VPSMakeError(spawnError, @"iOS no pudo iniciar el cliente OpenSSH del iPad.");
        return nil;
    }

    NSError *failure = nil;
    if (inputPipe[1] >= 0 && (fcntl(inputPipe[1], F_SETNOSIGPIPE, 1) < 0 || fcntl(inputPipe[1], F_SETFL, O_NONBLOCK) < 0)) {
        failure = VPSMakeError(errno, @"No se pudo preparar el canal de entrada de OpenSSH.");
    }
    if (fcntl(outputPipe[0], F_SETFL, O_NONBLOCK) < 0 || fcntl(errorPipe[0], F_SETFL, O_NONBLOCK) < 0) {
        failure = VPSMakeError(errno, @"No se pudo preparar la salida de OpenSSH.");
    }

    NSMutableData *stdoutData = [NSMutableData data];
    NSMutableData *stderrData = [NSMutableData data];
    BOOL stdoutOpen = YES, stderrOpen = YES, childExited = NO;
    int childStatus = 0;
    NSUInteger offset = 0;
    const uint8_t *bytes = input.bytes;
    NSTimeInterval startedAt = [NSProcessInfo processInfo].systemUptime;
    while (!failure && (stdoutOpen || stderrOpen || !childExited)) {
        struct pollfd descriptors[3];
        nfds_t count = 0;
        if (stdoutOpen) descriptors[count++] = (struct pollfd){outputPipe[0], POLLIN | POLLHUP, 0};
        if (stderrOpen) descriptors[count++] = (struct pollfd){errorPipe[0], POLLIN | POLLHUP, 0};
        if (inputPipe[1] >= 0) descriptors[count++] = (struct pollfd){inputPipe[1], POLLOUT | POLLHUP, 0};
        if (poll(descriptors, count, 125) < 0) {
            if (errno == EINTR) continue;
            failure = VPSMakeError(errno, @"Se interrumpió el canal de OpenSSH.");
        }
        if (inputPipe[1] >= 0) {
            ssize_t written = write(inputPipe[1], bytes + offset, input.length - offset);
            if (written > 0) offset += (NSUInteger)written;
            BOOL inputClosed = written < 0 && errno != EAGAIN && errno != EWOULDBLOCK && errno != EINTR;
            if (offset == input.length || inputClosed) VPSCloseFD(&inputPipe[1]);
        }
        if ((stdoutOpen && !VPSAppendPipe(outputPipe[0], stdoutData, &stdoutOpen))
            || (stderrOpen && !VPSAppendPipe(errorPipe[0], stderrData, &stderrOpen))) {
            failure = VPSMakeError(EOVERFLOW, @"El servidor devolvió una respuesta mayor que el límite de la app.");
        }
        if (!childExited) {
            pid_t result = waitpid(process, &childStatus, WNOHANG);
            childExited = result == process || (result < 0 && errno == ECHILD);
            if (result < 0 && errno != EINTR) failure = VPSMakeError(errno, @"No se pudo obtener el resultado de OpenSSH.");
        }
        if (!failure && [NSProcessInfo processInfo].systemUptime - startedAt > timeout) {
            failure = VPSMakeError(ETIMEDOUT, @"La conexión SSH excedió el tiempo de espera.");
        }
    }
    if (!childExited) {
        kill(process, SIGKILL);
        while (waitpid(process, &childStatus, 0) < 0 && errno == EINTR) {}
    }
    VPSCloseFD(&inputPipe[1]);
    VPSCloseFD(&outputPipe[0]); VPSCloseFD(&errorPipe[0]);
    if (failure) {
        if (error) *error = failure;
        return nil;
    }
    int exitCode = WIFEXITED(childStatus) ? WEXITSTATUS(childStatus) : 128 + (WIFSIGNALED(childStatus) ? WTERMSIG(childStatus) : 0);
    NSString *stdoutText = [[NSString alloc] initWithData:stdoutData encoding:NSUTF8StringEncoding]
        ?: [[NSString alloc] initWithData:stdoutData encoding:NSISOLatin1StringEncoding] ?: @"";
    NSString *stderrText = [[NSString alloc] initWithData:stderrData encoding:NSUTF8StringEncoding] ?: @"";
    if (exitCode != 0) {
        NSString *detail = [stderrText stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (detail.length > 240) detail = [detail substringToIndex:240];
        if (!detail.length) detail = @"El servidor rechazó la conexión SSH.";
        if (error) *error = VPSMakeError(exitCode, detail);
        return nil;
    }
    return @{ @"stdout":stdoutText, @"stderr":stderrText, @"exitCode":@(exitCode) };
}
