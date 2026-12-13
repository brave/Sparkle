#import <AppKit/NSRunningApplication.h>
#include <errno.h>
#include <signal.h>

// The process that started Autoupdate may have exited while another instance
// still needs the framework and helpers inside this particular copy of the app.
static inline BOOL SUHostIsRunningAtURL(NSURL *hostURL, NSArray<NSRunningApplication *> *applications)
{
    NSURL *resolvedHostURL = hostURL.URLByResolvingSymlinksInPath;
    for (NSRunningApplication *application in applications) {
        if (application.terminated || ![application.bundleURL.URLByResolvingSymlinksInPath isEqual:resolvedHostURL]) {
            continue;
        }

        // Launch Services may still list the process whose exit we just observed.
        pid_t pid = application.processIdentifier;
        if (pid > 0 && kill(pid, 0) == -1 && errno == ESRCH) {
            continue;
        }
        return YES;
    }
    return NO;
}
