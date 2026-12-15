//
//  WLAutoReplyDelegate.m
//  MacBlueTelnet
//
//  Created by K.O.ed on 08-3-28.
//  Copyright 2008 net9.org. All rights reserved.
//


#import "WLMessageDelegate.h"
#import "WLConnection.h"
#import "WLSite.h"
#import "WLTabView.h"
#import "WLMainFrameController.h"
#import "WLUserNotificationCenterDelegate.h"

@implementation WLMessageDelegate

- (instancetype)init {
    self = [super init];
    if (self) {
    }
    return self;
}

- (instancetype)initWithConnection:(WLConnection *)connection {
    self = [self init];
    if (self)
        [self setConnection:connection];
    return self;
}


- (void)setConnection:(WLConnection *)connection {
    _connection = connection;
}

- (void)connectionDidReceiveNewMessage:(NSString *)message
                            fromCaller:(NSString *)callerName {
    WLTabView *view = [WLMainFrameController sharedInstance].tabView;
    if (_connection != view.frontMostConnection || !NSApp.active) {
        // not in focus
        [_connection increaseMessageCount:1];
        if (!NSUserNotificationCenter.defaultUserNotificationCenter.delegate) {
            NSUserNotificationCenter.defaultUserNotificationCenter.delegate = WLUserNotificationCenterDelegate.sharedInstance;
        }
        NSUserNotification *notification = [[NSUserNotification alloc] init];
        notification.title = callerName;
        notification.informativeText = message;
        notification.userInfo = @{ @"identifier" : [NSData dataWithBytes:&_connection length:__SIZEOF_POINTER__] };
        [NSUserNotificationCenter.defaultUserNotificationCenter deliverNotification:notification];
    }
}

@end
