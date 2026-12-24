// Loaded into Apple's /usr/bin/perl, because macOS only tells its own programs what is playing.
// Writes one line of JSON to stdout per change. Reads one MediaRemote command number per line from stdin.
#import <Foundation/Foundation.h>
#import <ImageIO/ImageIO.h>
#import <dlfcn.h>

static void (*getInfo)(dispatch_queue_t, void (^)(NSDictionary *));
static void (*getIsPlaying)(dispatch_queue_t, void (^)(Boolean));
static void (*getCommands)(dispatch_queue_t, void (^)(CFArrayRef));
static int (*commandNumber)(id);
static Boolean (*sendCommand)(int, NSDictionary *);

/// Shrinks the cover so Dollop never holds the full-size picture.
static NSString *thumbnail(NSData *data) {
    if (!data) return nil;
    CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)data, NULL);
    if (!source) return nil;
    CGImageRef image = CGImageSourceCreateThumbnailAtIndex(source, 0, (__bridge CFDictionaryRef)@{
        (id)kCGImageSourceCreateThumbnailFromImageAlways: @YES,
        (id)kCGImageSourceCreateThumbnailWithTransform: @YES,
        (id)kCGImageSourceThumbnailMaxPixelSize: @256,
    });
    CFRelease(source);
    if (!image) return nil;
    NSMutableData *jpeg = [NSMutableData data];
    CGImageDestinationRef destination =
        CGImageDestinationCreateWithData((__bridge CFMutableDataRef)jpeg, CFSTR("public.jpeg"), 1, NULL);
    CGImageDestinationAddImage(destination, image, NULL);
    CGImageDestinationFinalize(destination);
    CFRelease(destination);
    CGImageRelease(image);
    return [jpeg base64EncodedStringWithOptions:0];
}

/// Browsers often have nothing to skip to, so Dollop needs to know which buttons work.
static BOOL supports(CFArrayRef commands, int command) {
    for (id info in (__bridge NSArray *)commands) if (commandNumber(info) == command) return YES;
    return NO;
}

static void report(void) {
    dispatch_queue_t main = dispatch_get_main_queue();
    getInfo(main, ^(NSDictionary *info) {
        getIsPlaying(main, ^(Boolean isPlaying) {
            getCommands(main, ^(CFArrayRef commands) {
                static NSString *last;
                NSString *title = info[@"kMRMediaRemoteNowPlayingInfoTitle"];
                if (isPlaying && !title.length) return; // browsers send the title a moment later
                NSMutableDictionary *track = [@{
                    @"isPlaying": @((BOOL)isPlaying),
                    @"canSkip": @(supports(commands, 4)),
                    @"canGoBack": @(supports(commands, 5)),
                } mutableCopy];
                track[@"title"] = title;
                track[@"artist"] = info[@"kMRMediaRemoteNowPlayingInfoArtist"];
                track[@"cover"] = thumbnail(info[@"kMRMediaRemoteNowPlayingInfoArtworkData"]);
                NSData *json = [NSJSONSerialization dataWithJSONObject:track options:NSJSONWritingSortedKeys error:nil];
                NSString *line = [[NSString alloc] initWithData:json encoding:NSUTF8StringEncoding];
                if ([line isEqualToString:last]) return;
                last = line;
                puts(line.UTF8String);
                fflush(stdout);
            });
        });
    });
}

/// One change arrives as a burst of notifications: title, then cover, then controls.
static void reportSoon(void) {
    static int latest;
    int mine = ++latest;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC / 5), dispatch_get_main_queue(), ^{
        if (mine == latest) report();
    });
}

static void observe(NSString *name, void (*handler)(void)) {
    [NSNotificationCenter.defaultCenter addObserverForName:name object:nil queue:NSOperationQueue.mainQueue
                                                usingBlock:^(NSNotification *note) { handler(); }];
}

__attribute__((visibility("default"))) void run(void) {
    void *remote = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_NOW);
    getInfo = dlsym(remote, "MRMediaRemoteGetNowPlayingInfo");
    getIsPlaying = dlsym(remote, "MRMediaRemoteGetNowPlayingApplicationIsPlaying");
    getCommands = dlsym(remote, "MRMediaRemoteGetSupportedCommands");
    commandNumber = dlsym(remote, "MRMediaRemoteCommandInfoGetCommand");
    sendCommand = dlsym(remote, "MRMediaRemoteSendCommand");
    void (*subscribe)(dispatch_queue_t) = dlsym(remote, "MRMediaRemoteRegisterForNowPlayingNotifications");
    if (!getInfo || !getIsPlaying || !getCommands || !commandNumber || !sendCommand || !subscribe) exit(1);

    subscribe(dispatch_get_main_queue());
    observe(@"kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification", report);
    observe(@"kMRMediaRemoteNowPlayingInfoDidChangeNotification", reportSoon);
    observe(@"_MRMediaRemotePlayerSupportedCommandsDidChangeNotification", reportSoon);
    NSFileHandle.fileHandleWithStandardInput.readabilityHandler = ^(NSFileHandle *input) {
        NSData *data = input.availableData;
        if (!data.length) exit(0); // Dollop has quit
        sendCommand([[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding].intValue, nil);
    };
    report();
    CFRunLoopRun();
}
