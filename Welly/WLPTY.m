//
//  WLPTY.m
//  Welly
//
//  Created by boost @ 9# on 7/13/08.
//  Copyright 2008 Xi Wang. All rights reserved.

//  YLSSH.m
//  MacBlueTelnet
//
//  Created by Lan Yung-Luen on 12/7/07.
//  Copyright 2007 yllan.org. All rights reserved.
//

/* Code from iTerm : PTYTask.m */

#include <util.h>
#include <sys/types.h>
#include <sys/time.h>
#include <sys/ioctl.h>
#include <unistd.h>
#include <termios.h>
#import <CFNetwork/CFNetwork.h>
#import "WLGlobalConfig.h"
#import "WLPTY.h"
#import "WLProxy.h"

#define CTRLKEY(c)   ((c)-'A'+1)

@implementation WLPTY {
    pid_t _pid;
    int _fd;
    BOOL _connecting;
    // 原生 WebSocket 路徑（B-2）狀態
    BOOL _nativeMode;
    BOOL _closedByUser;
    NSURLSessionWebSocketTask *_wsTask;
    NSURLSession *_wsSession;
    NSOperationQueue *_wsQueue;
}

+ (NSString *)parse:(NSString *)addr withIdentityFile:(NSString *)identityFile {
    // trim whitespaces
    addr = [addr stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    // no longer support raw commands; convert to URL-style addr + options
    NSMutableString *options = [NSMutableString string];
    NSRange range = [addr rangeOfString:@" "];
    if (range.length > 0) {
        NSArray<NSString *> *components = [addr componentsSeparatedByString:@" "];
        for (NSUInteger i = 1; i < [components count]; ++i) {
            NSString *component = [components objectAtIndex:i];
            // heuristic: if a component has ".", then it's an address, otherwise it's an option
            if ([component rangeOfString:@"."].length > 0) {
                addr = [NSString stringWithFormat:@"%@://%@", [components objectAtIndex:0], component];
            } else if (component.length > 0) {
                [options appendFormat:@" %@", component];
            }
        }
    }
    // check protocol
    enum {SC_TELNET, SC_SSH, SC_WEBSOCKET} scheme = SC_TELNET;
    NSString *port = nil;
    if ([addr.lowercaseString hasPrefix:@"ssh://"] ||
        [addr.lowercaseString hasPrefix:@"ssh1://"] ||
        [addr.lowercaseString hasPrefix:@"ssh2://"]) {
        // ssh1:// is only kept for compatibility with old site data;
        // the system ssh will only negotiate SSH-2 anyway
        scheme = SC_SSH;
        range = [addr rangeOfString:@"://"];
        addr = [addr substringFromIndex:range.location + range.length];
    } else if ([addr.lowercaseString hasPrefix:@"ws://"] ||
               [addr.lowercaseString hasPrefix:@"wss://"]) {
        scheme = SC_WEBSOCKET;
    } else {
        scheme = SC_TELNET;
        range = [addr rangeOfString:@"://"];
        if (range.length > 0)
            addr = [addr substringFromIndex:range.location + range.length];
    }
    // check port
    if (scheme != SC_WEBSOCKET) {
        range = [addr rangeOfString:@":"];
        if (range.length > 0) {
            port = [addr substringFromIndex:range.location + range.length];
            addr = [addr substringToIndex:range.location];
        }
    }
    // make the command
    NSString *path;
    NSString *fmt;
    switch (scheme) {
        case SC_SSH:
            if (port == nil)
                port = @"22";
            if (identityFile) {
                path = [NSString stringWithFormat:@"/usr/bin/ssh -i %@ -o StrictHostKeyChecking=accept-new",
                        identityFile];
                fmt = @"%@%@ -p %4$@ -x %3$@";
            } else {
                path = @"/usr/bin/ssh -o StrictHostKeyChecking=accept-new";
                fmt = @"%@%@ -p %4$@ -x %3$@";
            }
            break;
        case SC_WEBSOCKET:
            path = [[NSBundle mainBundle] pathForResource:@"websocat" ofType:@""];
            fmt = @"%@%@ -b --origin app://welly %@";
            break;
        case SC_TELNET:
        default:
            path = @"/usr/bin/nc";
            if (port == nil)
                port = @"23";
            range = [addr rangeOfString:@"@"];
            // remove username for telnet
            if (range.length > 0)
                addr = [addr substringFromIndex:range.location + range.length];
            // "-" before the port number forces the initial option negotiation
            fmt = @"%@%@ %@ %@";
    }
    NSString *r = [NSString stringWithFormat:fmt, path, options, addr, port];
    return r;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _pid = 0;
        _fd = -1;
    }
    return self;
}

- (void)dealloc {
    [self close];
}

- (void)close {
    if (_nativeMode) {
        _nativeMode = NO;
        if (_closedByUser)
            return;
        _closedByUser = YES;
        NSURLSessionWebSocketTask *task = _wsTask;
        _wsTask = nil;
        if (task)
            [task cancelWithCloseCode:NSURLSessionWebSocketCloseCodeNormalClosure reason:nil];
        [_wsSession finishTasksAndInvalidate];
        _wsSession = nil;
        _wsQueue = nil;
        [_delegate protocolDidClose:self];
        return;
    }
    if (_pid > 0) {
        kill(_pid, SIGKILL);
        waitpid(_pid, NULL, WNOHANG);
        _pid = 0;
    }
    if (_fd >= 0) {
        close(_fd);
        _fd = -1;
        [_delegate protocolDidClose:self];
    }
}

- (BOOL)connect:(NSString *)addr withIdentityFile:(NSString *)identityFile {
    return [self connect:addr withIdentityFile:identityFile password:nil];
}

- (BOOL)connect:(NSString *)addr withPassword:(NSData *)password {
    return [self connect:addr withIdentityFile:nil password:password];
}

- (BOOL)connect:(NSString *)addr withIdentityFile:(NSString *)identityFile password:(NSData *)password {
    // WebSocket 原生路徑：不使用 forkpty/websocat
    if ([WLPTY isWebSocketAddress:addr] && [WLPTY nativeWebSocketEnabled])
        return [self connectNativeWebSocket:addr];

    char slaveName[PATH_MAX];
    struct termios term;
    struct winsize size;
    
    term.c_iflag = ICRNL | IXON | IXANY | IMAXBEL | BRKINT;
    term.c_oflag = OPOST | ONLCR;
    term.c_cflag = CREAD | CS8 | HUPCL;
    term.c_lflag = ICANON | ISIG | IEXTEN | ECHO | ECHOE | ECHOK | ECHOKE | ECHOCTL;
    
    term.c_cc[VEOF]      = CTRLKEY('D');
    term.c_cc[VEOL]      = -1;
    term.c_cc[VEOL2]     = -1;
    term.c_cc[VERASE]    = 0x7f;	// DEL
    term.c_cc[VWERASE]   = CTRLKEY('W');
    term.c_cc[VKILL]     = CTRLKEY('U');
    term.c_cc[VREPRINT]  = CTRLKEY('R');
    term.c_cc[VINTR]     = CTRLKEY('C');
    term.c_cc[VQUIT]     = 0x1c;	// Control+backslash
    term.c_cc[VSUSP]     = CTRLKEY('Z');
    term.c_cc[VDSUSP]    = CTRLKEY('Y');
    term.c_cc[VSTART]    = CTRLKEY('Q');
    term.c_cc[VSTOP]     = CTRLKEY('S');
    term.c_cc[VLNEXT]    = -1;
    term.c_cc[VDISCARD]  = -1;
    term.c_cc[VMIN]      = 1;
    term.c_cc[VTIME]     = 0;
    term.c_cc[VSTATUS]   = -1;
    
    term.c_ispeed = B38400;
    term.c_ospeed = B38400;
    size.ws_col = [WLGlobalConfig sharedInstance].column;
    size.ws_row = [WLGlobalConfig sharedInstance].row;
    size.ws_xpixel = 0;
    size.ws_ypixel = 0;
    
    NSArray *a = [[WLPTY parse:addr withIdentityFile:identityFile] componentsSeparatedByString:@" "];
    _pid = forkpty(&_fd, slaveName, &term, &size);
    if (_pid == 0) { /* child */
        if ([(NSString *)a[0] hasSuffix:@"ssh"]) {
            a = [[a arrayByAddingObject:@"-o"]
                 arrayByAddingObject:[NSString stringWithFormat:@"UserKnownHostsFile=\"%@\"",
                                      [[WLGlobalConfig tmpDirectory] stringByAppendingPathComponent:@"known_hosts"]]];
            NSString *proxyCommand = [WLProxy proxyCommandWithAddress:_proxyAddress type:_proxyType];
            if (proxyCommand) {
                proxyCommand = [@"ProxyCommand=" stringByAppendingString:proxyCommand];
                a = [[a arrayByAddingObject:@"-o"] arrayByAddingObject:proxyCommand];
            }
        } else if ([(NSString *)a[0] hasSuffix:@"websocat"] && _proxyType == WLSocksProxy) {
            a = [[a arrayByAddingObject:@"--socks5"]
                 arrayByAddingObject:[_proxyAddress stringByReplacingOccurrencesOfString:@"localhost"
                                                                              withString:@"127.0.0.1"]];
        }
        NSInteger n = a.count;
        char *argv[n+1];
        for (int i = 0; i < n; ++i)
        argv[i] = (char *)[a[i] UTF8String];
        argv[n] = NULL;
        char *envp[2];
        envp[0] = (char *)"PATH=/usr/bin:/bin:/usr/sbin:/sbin";
        envp[1] = NULL;
        execve(argv[0], argv, envp);
        perror(argv[0]);
        sleep(-1); // don't bother
    } else { /* parent */
        int one = 1;
        ioctl(_fd, TIOCPKT, &one);
        cfmakeraw(&term);
        tcsetattr(_fd, TCSANOW, &term);
        [NSThread detachNewThreadSelector:@selector(readLoop:) toTarget:[self class] withObject:self];
    }
    
    _connecting = YES;
    [_delegate protocolWillConnect:self];
    return YES;
}

+ (BOOL)isWebSocketAddress:(NSString *)addr {
    NSString *trimmed = [addr stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    NSString *lower = [trimmed lowercaseString];
    return [lower hasPrefix:@"ws://"] || [lower hasPrefix:@"wss://"];
}

+ (BOOL)nativeWebSocketEnabled {
    // 預設啟用；要退回 websocat 路徑：
    // defaults write com.purevita.Welly NativeWebSocket -bool NO
    id value = [[NSUserDefaults standardUserDefaults] objectForKey:@"NativeWebSocket"];
    return value == nil ? YES : [value boolValue];
}

- (BOOL)connectNativeWebSocket:(NSString *)addr {
    // 位址若含空格，第一段之後是 websocat 專用選項，原生路徑忽略
    NSString *urlString = [addr stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    NSRange spaceRange = [urlString rangeOfString:@" "];
    if (spaceRange.location != NSNotFound)
        urlString = [urlString substringToIndex:spaceRange.location];

    NSURLComponents *components = [NSURLComponents componentsWithString:urlString];
    if (components.URL == nil) {
        NSLog(@"WLPTY: invalid WebSocket address: %@", urlString);
        [_delegate protocolDidClose:self];
        return NO;
    }
    // 用户名由 WLConnection 的 login 當連線數據送出，網關不使用 userinfo
    components.user = nil;
    components.password = nil;

    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:components.URL];
    // 對齊 websocat 的 --origin app://welly
    [request setValue:@"app://welly" forHTTPHeaderField:@"Origin"];

    NSURLSessionConfiguration *configuration = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    // 顯式設定代理字典（空字典＝直接連線），對齊 websocat 不使用系統代理的行為
    NSDictionary *proxyDictionary = [self webSocketProxyDictionary];
    if (proxyDictionary)
        configuration.connectionProxyDictionary = proxyDictionary;
    else
        configuration.connectionProxyDictionary = @{};

    _wsQueue = [[NSOperationQueue alloc] init];
    _wsQueue.maxConcurrentOperationCount = 1;
    _wsSession = [NSURLSession sessionWithConfiguration:configuration
                                              delegate:nil
                                         delegateQueue:_wsQueue];
    _wsTask = [_wsSession webSocketTaskWithRequest:request];
    if (_wsTask == nil) {
        NSLog(@"WLPTY: failed to create WebSocket task for %@", urlString);
        [_wsSession finishTasksAndInvalidate];
        _wsSession = nil;
        _wsQueue = nil;
        [_delegate protocolDidClose:self];
        return NO;
    }
    _nativeMode = YES;
    _closedByUser = NO;

    _connecting = YES;
    [_delegate protocolWillConnect:self];
    [_wsTask resume];
    [self receiveNextWebSocketMessage];
    return YES;
}

- (NSDictionary *)webSocketProxyDictionary {
    NSString *host = nil;
    NSInteger port = 0;
    NSUInteger colon = [_proxyAddress rangeOfString:@":"].location;
    if (colon == NSNotFound) {
        host = _proxyAddress;
    } else {
        host = [_proxyAddress substringToIndex:colon];
        port = [[_proxyAddress substringFromIndex:colon + 1] integerValue];
    }
    if (host.length == 0)
        host = @"localhost";
    // 對齊 websocat --socks5：localhost 換成 127.0.0.1
    host = [host stringByReplacingOccurrencesOfString:@"localhost" withString:@"127.0.0.1"];

    switch (_proxyType) {
        case WLSocksProxy:
            if (port == 0) port = 1080;
            return @{(__bridge id)kCFProxyTypeKey : (__bridge id)kCFProxyTypeSOCKS,
                     (__bridge id)kCFProxyHostNameKey : host,
                     (__bridge id)kCFProxyPortNumberKey : @(port)};
        case WLHttpProxy:
            if (port == 0) port = 80;
            return @{(__bridge id)kCFProxyTypeKey : (__bridge id)kCFProxyTypeHTTP,
                     (__bridge id)kCFProxyHostNameKey : host,
                     (__bridge id)kCFProxyPortNumberKey : @(port)};
        case WLHttpsProxy:
            if (port == 0) port = 443;
            return @{(__bridge id)kCFProxyTypeKey : (__bridge id)kCFProxyTypeHTTP,
                     (__bridge id)kCFProxyHostNameKey : host,
                     (__bridge id)kCFProxyPortNumberKey : @(port)};
        default:
            return nil;
    }
}

- (void)receiveNextWebSocketMessage {
    NSURLSessionWebSocketTask *task = _wsTask;
    if (task == nil)
        return;
    __weak WLPTY *weakSelf = self;
    [task receiveMessageWithCompletionHandler:^(NSURLSessionWebSocketMessage *message, NSError *error) {
        WLPTY *strongSelf = weakSelf;
        if (strongSelf == nil || task != strongSelf->_wsTask)
            return; // 已關閉或已重連，忽略舊回調
        if (error != nil) {
            NSLog(@"WLPTY: WebSocket receive error: %@", error.localizedDescription);
            [strongSelf performSelectorOnMainThread:@selector(close) withObject:nil waitUntilDone:NO];
            return;
        }
        NSData *data = nil;
        switch (message.type) {
            case NSURLSessionWebSocketMessageTypeData:
                data = message.data;
                break;
            case NSURLSessionWebSocketMessageTypeString:
                data = [message.string dataUsingEncoding:NSUTF8StringEncoding];
                break;
            default:
                break; // ping/pong 由系統處理，無需交付
        }
        if (data.length > 0)
            [strongSelf performSelectorOnMainThread:@selector(recv:) withObject:data waitUntilDone:NO];
        [strongSelf receiveNextWebSocketMessage];
    }];
}

- (void)recv:(NSData *)data {
    if (_connecting) {
        _connecting = NO;
        [_delegate protocolDidConnect:self];
    }
    [_delegate protocolDidRecv:self data:data];
}

- (void)send:(NSData *)data {
    if (_nativeMode) {
        if (_closedByUser || _connecting || _wsTask == nil)
            return;
        if (![NSThread isMainThread]) {
            // 統一在主執行緒送出，確保訊息順序
            [self performSelectorOnMainThread:@selector(send:) withObject:data waitUntilDone:NO];
            return;
        }
        [_delegate protocolWillSend:self data:data];
        NSURLSessionWebSocketTask *task = _wsTask;
        __weak WLPTY *weakSelf = self;
        NSURLSessionWebSocketMessage *message = [[NSURLSessionWebSocketMessage alloc] initWithData:data];
        [task sendMessage:message completionHandler:^(NSError *error) {
            WLPTY *strongSelf = weakSelf;
            if (strongSelf == nil || task != strongSelf->_wsTask)
                return;
            if (error != nil && !strongSelf->_closedByUser) {
                NSLog(@"WLPTY: WebSocket send error: %@", error.localizedDescription);
                [strongSelf performSelectorOnMainThread:@selector(close) withObject:nil waitUntilDone:NO];
            }
        }];
        return;
    }
    fd_set writefds, errorfds;
    struct timeval timeout;
    NSInteger chunkSize;
    
    if (_fd < 0 || _connecting) // disable input when connecting
        return;
    
    [_delegate protocolWillSend:self data:data];
    
    const char *msg = data.bytes;
    NSInteger length = data.length;
    while (length > 0) {
        FD_ZERO(&writefds);
        FD_ZERO(&errorfds);
        FD_SET(_fd, &writefds);
        FD_SET(_fd, &errorfds);
        
        timeout.tv_sec = 0;
        timeout.tv_usec = 100000;
        
        int result = select(_fd + 1, NULL, &writefds, &errorfds, &timeout);
        
        if (result == 0) {
            NSLog(@"timeout!");
            break;
        } else if (result < 0) { // error
            [self close];    
            break;
        }
        
        if (length > 4096) chunkSize = 4096;
        else chunkSize = length;
        
        NSInteger size = write(_fd, msg, chunkSize);
        if (size < 0)
            break;
        
        msg += size;
        length -= size;
    }
}

// NOTE: retain pty before starting the thread
+ (void)readLoop:(WLPTY *)pty {
    fd_set readfds, errorfds;
    BOOL exit = NO;
    unsigned char buf[4096];
    NSInteger iterationCount = 0;
    NSInteger result = 0;
    
    while (!exit) {
        iterationCount = 1;
        
        @autoreleasepool {
            while (!exit && iterationCount % 5000 != 0) {
                FD_ZERO(&readfds);
                FD_ZERO(&errorfds);
                
                FD_SET(pty->_fd, &readfds);
                FD_SET(pty->_fd, &errorfds);
                
                result = select(pty->_fd + 1, &readfds, NULL, &errorfds, NULL);
                
                if (result < 0) {       // error
                    exit = YES;
                    break;
                } else if (FD_ISSET(pty->_fd, &errorfds)) {
                    result = read(pty->_fd, buf, 1);
                    if (result == 0) {  // session close
                        exit = YES;
                    }
                } else if (FD_ISSET(pty->_fd, &readfds)) {
                    result = read(pty->_fd, buf, sizeof(buf));
                    if (result > 1) {
                        [pty performSelectorOnMainThread:@selector(recv:)
                                              withObject:[[NSData alloc] initWithBytes:buf+1 length:result-1]
                                           waitUntilDone:NO];
                    }
                    if (result == 0) {
                        exit = YES;
                    }
                }
                
                iterationCount++;
            }
        }
    }
    
    if (result >= 0) {
        [pty performSelectorOnMainThread:@selector(close) withObject:nil waitUntilDone:NO];
    }
    
    [NSThread exit];
}
@end
