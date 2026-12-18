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
#import <Network/Network.h>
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
    // 原生 TCP 路徑（B-3）狀態
    BOOL _tcpMode;
    nw_connection_t _tcpConnection;
    dispatch_queue_t _tcpQueue;
    NSInteger _tcpGeneration;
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
    // 只有 SSH 位址會進入此方法：Telnet 已改走原生 TCP 路徑、
    // WebSocket 改走原生 WS 路徑。ssh1:// 僅保留相容舊站台資料，
    // 系統 ssh 只 Negotiate SSH-2。
    NSString *port = nil;
    range = [addr rangeOfString:@"://"];
    if (range.length > 0)
        addr = [addr substringFromIndex:range.location + range.length];
    // check port
    range = [addr rangeOfString:@":"];
    if (range.length > 0) {
        port = [addr substringFromIndex:range.location + range.length];
        addr = [addr substringToIndex:range.location];
    }
    if (port == nil)
        port = @"22";
    // make the command
    NSString *path;
    if (identityFile) {
        path = [NSString stringWithFormat:@"/usr/bin/ssh -i %@ -o StrictHostKeyChecking=accept-new",
                identityFile];
    } else {
        path = @"/usr/bin/ssh -o StrictHostKeyChecking=accept-new";
    }
    NSString *fmt = @"%@%@ -p %4$@ -x %3$@";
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
    if (_tcpMode) {
        _tcpMode = NO;
        _tcpGeneration += 1; // 使目前連線的所有回呼失效
        if (_closedByUser)
            return;
        _closedByUser = YES;
        nw_connection_t connection = _tcpConnection;
        _tcpConnection = nil;
        _tcpQueue = nil;
        if (connection != NULL)
            nw_connection_cancel(connection);
        [_delegate protocolDidClose:self];
        return;
    }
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
    // WebSocket 原生路徑：不使用 forkpty
    if ([WLPTY isWebSocketAddress:addr])
        return [self connectNativeWebSocket:addr];

    // B-3：非 SSH 位址（Telnet）改走原生 TCP 路徑，不使用 forkpty／nc
    if (![WLPTY isSSHAddress:addr])
        return [self connectNativeTCP:addr];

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

+ (BOOL)isSSHAddress:(NSString *)addr {
    NSString *trimmed = [addr stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    NSString *lower = [trimmed lowercaseString];
    return [lower hasPrefix:@"ssh://"] || [lower hasPrefix:@"ssh1://"] || [lower hasPrefix:@"ssh2://"];
}

- (BOOL)connectNativeWebSocket:(NSString *)addr {
    // 位址若含空格，第一段之後是選項，原生路徑忽略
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
    // 設定 Origin header
    [request setValue:@"app://welly" forHTTPHeaderField:@"Origin"];

    NSURLSessionConfiguration *configuration = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    // 顯式設定代理字典（空字典＝直接連線），不使用系統代理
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
    // SOCKS5 proxy：localhost 換成 127.0.0.1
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

- (BOOL)connectNativeTCP:(NSString *)addr {
    // 位址若含空格，第一段之後是選項，原生路徑忽略
    NSString *addrString = [addr stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    NSRange spaceRange = [addrString rangeOfString:@" "];
    if (spaceRange.location != NSNotFound)
        addrString = [addrString substringToIndex:spaceRange.location];
    // 去掉 scheme 前綴（telnet:// 或無前綴）
    NSRange schemeRange = [addrString rangeOfString:@"://"];
    if (schemeRange.location != NSNotFound)
        addrString = [addrString substringFromIndex:schemeRange.location + schemeRange.length];
    // 去掉用户名（與舊 nc 路徑一致；用户名由 WLConnection 的 login 當連線數據送出）
    NSRange atRange = [addrString rangeOfString:@"@"];
    if (atRange.location != NSNotFound)
        addrString = [addrString substringFromIndex:atRange.location + atRange.length];
    // 拆分 host:port，預設 23
    NSString *host = addrString;
    NSString *port = @"23";
    NSRange colonRange = [addrString rangeOfString:@":"];
    if (colonRange.location != NSNotFound) {
        host = [addrString substringToIndex:colonRange.location];
        port = [addrString substringFromIndex:colonRange.location + colonRange.length];
        if (port.length == 0)
            port = @"23";
    }
    if (host.length == 0) {
        NSLog(@"WLPTY: invalid Telnet address: %@", addr);
        [_delegate protocolDidClose:self];
        return NO;
    }

    nw_endpoint_t endpoint = nw_endpoint_create_host(host.UTF8String, port.UTF8String);
    if (endpoint == NULL) {
        NSLog(@"WLPTY: failed to create endpoint for %@:%@", host, port);
        [_delegate protocolDidClose:self];
        return NO;
    }
    // 明文 TCP（Telnet）：禁用 TLS；空的 nw_parameters_create() 沒有
    // protocol stack， connection 會以 Invalid argument 失敗
    nw_parameters_t parameters = nw_parameters_create_secure_tcp(NW_PARAMETERS_DISABLE_PROTOCOL,
                                                                 NW_PARAMETERS_DEFAULT_CONFIGURATION);
    if (parameters == NULL) {
        NSLog(@"WLPTY: failed to create TCP parameters");
        [_delegate protocolDidClose:self];
        return NO;
    }
    _tcpConnection = nw_connection_create(endpoint, parameters);
    if (_tcpConnection == NULL) {
        NSLog(@"WLPTY: failed to create connection for %@:%@", host, port);
        [_delegate protocolDidClose:self];
        return NO;
    }
    _tcpMode = YES;
    _closedByUser = NO;
    _tcpGeneration += 1;
    NSInteger generation = _tcpGeneration;

    // 回呼队列必須在 start 前設定，否則事件回呼不會被派發
    // （C API 不會像 Swift 版 NWConnection 自動建立队列）
    _tcpQueue = dispatch_queue_create("com.purevita.Welly.tcp", DISPATCH_QUEUE_SERIAL);
    nw_connection_set_queue(_tcpConnection, _tcpQueue);

    __weak WLPTY *weakSelf = self;
    nw_connection_set_state_changed_handler(_tcpConnection, ^(nw_connection_state_t state, nw_error_t error) {
        WLPTY *strongSelf = weakSelf;
        // generation 檢查：close／重連後的舊連線回呼（如舊連線的 cancelled）
        // 若未擋下，會誤殺刚建立的新連線
        if (strongSelf == nil || strongSelf->_tcpGeneration != generation)
            return;
        switch (state) {
            case nw_connection_state_ready:
                [strongSelf receiveNextTCPData];
                break;
            case nw_connection_state_failed:
            case nw_connection_state_cancelled:
                [strongSelf performSelectorOnMainThread:@selector(close) withObject:nil waitUntilDone:NO];
                break;
            default:
                break;
        }
    });

    _connecting = YES;
    [_delegate protocolWillConnect:self];
    nw_connection_start(_tcpConnection);
    return YES;
}

- (void)receiveNextTCPData {
    nw_connection_t connection = _tcpConnection;
    if (connection == NULL)
        return;
    __weak WLPTY *weakSelf = self;
    nw_connection_receive(connection, 1, 4096, ^(dispatch_data_t content, nw_content_context_t context, bool is_complete, nw_error_t error) {
        WLPTY *strongSelf = weakSelf;
        if (strongSelf == nil || strongSelf->_tcpConnection != connection)
            return; // 已關閉，忽略過期回呼
        if (content != NULL) {
            NSMutableData *data = [NSMutableData data];
            dispatch_data_apply(content, ^bool(dispatch_data_t region, size_t offset, const void *bytes, size_t size) {
                [data appendBytes:bytes length:size];
                return true;
            });
            if (data.length > 0)
                [strongSelf performSelectorOnMainThread:@selector(recv:) withObject:data waitUntilDone:NO];
        }
        if (error != NULL || (content == NULL && is_complete)) {
            // 錯誤或對端關閉（TCP FIN）：結束連線
            [strongSelf performSelectorOnMainThread:@selector(close) withObject:nil waitUntilDone:NO];
            return;
        }
        [strongSelf receiveNextTCPData];
    });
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
    if (_tcpMode) {
        if (_closedByUser || _connecting || _tcpConnection == NULL)
            return;
        if (![NSThread isMainThread]) {
            // 統一在主執行緒送出，確保訊息順序
            [self performSelectorOnMainThread:@selector(send:) withObject:data waitUntilDone:NO];
            return;
        }
        [_delegate protocolWillSend:self data:data];
        nw_connection_t connection = _tcpConnection;
        __weak WLPTY *weakSelf = self;
        // 預設 destructor 會複製 buffer，可安全使用暫態 data
        dispatch_data_t content = dispatch_data_create(data.bytes, data.length,
                                                       dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0),
                                                       DISPATCH_DATA_DESTRUCTOR_DEFAULT);
        nw_connection_send(connection, content, NW_CONNECTION_DEFAULT_STREAM_CONTEXT, false,
                           ^(nw_error_t error) {
            WLPTY *strongSelf = weakSelf;
            if (strongSelf == nil || strongSelf->_tcpConnection != connection)
                return;
            if (error != NULL && !strongSelf->_closedByUser) {
                NSLog(@"WLPTY: TCP send error");
                [strongSelf performSelectorOnMainThread:@selector(close) withObject:nil waitUntilDone:NO];
            }
        });
        return;
    }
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
