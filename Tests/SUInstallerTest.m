//
//  SUInstallerTest.m
//  Sparkle
//
//  Created by Kornel on 24/04/2015.
//  Copyright (c) 2015 Sparkle Project. All rights reserved.
//

#import <Foundation/Foundation.h>
#import <XCTest/XCTest.h>
#import "SUHost.h"
#import "SUInstaller.h"
#import "SUInstallerProtocol.h"
#import <unistd.h>
#import "../Sparkle/Autoupdate/SURunningHost.h"

@interface SURunningHostFixture : NSObject
@property (nonatomic, copy) NSURL *bundleURL;
@property (nonatomic) pid_t processIdentifier;
@property (nonatomic, getter=isTerminated) BOOL terminated;
@end

@implementation SURunningHostFixture
@end

@interface SUInstallerTest : XCTestCase

@end

@implementation SUInstallerTest

- (void)testOnlyLiveInstancesOfTheSameBundleBlockInstallation
{
    NSURL *host = [NSURL fileURLWithPath:@"/Applications/Browser.app" isDirectory:YES];
    SURunningHostFixture *instance = [[SURunningHostFixture alloc] init];
    instance.processIdentifier = getpid();
    instance.bundleURL = host;
    NSArray *applications = @[instance];

    XCTAssertFalse(SUHostIsRunningAtURL(host, @[]));
    XCTAssertTrue(SUHostIsRunningAtURL(host, applications));
    instance.terminated = YES;
    XCTAssertFalse(SUHostIsRunningAtURL(host, applications));
    instance.terminated = NO;

    // A stale Launch Services entry can outlive its process.
    NSTask *task = [[NSTask alloc] init];
    task.executableURL = [NSURL fileURLWithPath:@"/usr/bin/true"];
    NSError *error = nil;
    XCTAssertTrue([task launchAndReturnError:&error]);
    [task waitUntilExit];
    instance.processIdentifier = task.processIdentifier;
    XCTAssertFalse(SUHostIsRunningAtURL(host, applications));

    instance.processIdentifier = getpid();
    instance.bundleURL = [NSURL fileURLWithPath:@"/Other/Browser.app" isDirectory:YES];
    XCTAssertFalse(SUHostIsRunningAtURL(host, applications));
}

- (void)setUp
{
    [super setUp];
    // Put setup code here. This method is called before the invocation of each test method in the class.
}

- (void)tearDown
{
    // Put teardown code here. This method is called after the invocation of each test method in the class.
    [super tearDown];
}

#if __clang_major__ >= 6
- (void)testInstallIfRoot
{
    uid_t uid = getuid();

    if (uid) {
        NSLog(@"Test must be run as root: sudo xctest -XCTest SUInstallerTest 'Sparkle Unit Tests.xctest'");
        return;
    }

    NSString *expectedDestination = @"/tmp/sparklepkgtest.app";
    NSFileManager *fm = [NSFileManager defaultManager];
    [fm removeItemAtPath:expectedDestination error:nil];
    XCTAssertFalse([fm fileExistsAtPath:expectedDestination isDirectory:nil]);

    XCTestExpectation *done = [self expectationWithDescription:@"install finished"];

    NSBundle *bundle = [NSBundle bundleForClass:[self class]];
    NSString *path = [bundle pathForResource:@"test" ofType:@"pkg"];
    XCTAssertNotNil(path);

    SUHost *host = [[SUHost alloc] initWithBundle:bundle];

    NSString *fileOperationToolPath = [bundle pathForResource:@""SPARKLE_FILEOP_TOOL_NAME ofType:@""];
    XCTAssertNotNil(fileOperationToolPath);
    
    NSError *installerError = nil;
    id<SUInstallerProtocol> installer = [SUInstaller installerForHost:host fileOperationToolPath:fileOperationToolPath updateDirectory:[path stringByDeletingLastPathComponent] error:&installerError];
    
    if (installer == nil) {
        XCTFail(@"Failed to retrieve installer: %@", installerError);
    }
    
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSError *initialInstallationError = nil;
        if (![installer performInitialInstallation:&initialInstallationError]) {
            XCTFail(@"Failed to perform initial installation: %@", initialInstallationError);
        }
        
        NSError *finalInstallationError = nil;
        if (![installer performFinalInstallationProgressBlock:nil error:&finalInstallationError]) {
            XCTFail(@"Failed to perform final installation with underlying error = %@ ; error = %@", [finalInstallationError.userInfo objectForKey:NSUnderlyingErrorKey], finalInstallationError);
        }
        
        XCTAssertTrue([fm fileExistsAtPath:expectedDestination isDirectory:nil]);
        [done fulfill];
    });

    [self waitForExpectationsWithTimeout:40 handler:nil];
    [fm removeItemAtPath:expectedDestination error:nil];
}
#endif

@end
