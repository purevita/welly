//
//  YLController.m
//  MacBlueTelnet
//
//  Created by Yung-Luen Lan on 9/11/07.
//  Copyright 2007 yllan.org. All rights reserved.

#import "WLMainFrameController.h"
#import "WLMainFrameController+TabControl.h"
#import "WLMainFrameController+FullScreen.h"

// Models
#import "WLConnection.h"
#import "WLSite.h"

// Panel Controllers
#import "WLSitesPanelController.h"
#import "WLEmoticonsPanelController.h"
#import "WLComposePanelController.h"
#import "WLPostDownloadDelegate.h"
#import "DBPrefsWindowController.h"

// Others
#import "WLGlobalConfig.h"
#import "WLAnsiColorOperationManager.h"
#import "WLMessageDelegate.h"

#import "WLNotifications.h"

// End
#import "SynthesizeSingleton.h"
#import "Welly-Swift.h"

@interface WLMainFrameController () {
    NSView *_addressFieldContentView;
}

- (void)loadLastConnections;
- (void)updateSitesMenuWithSites:(NSArray *)sites;
- (void)setupUnifiedToolbar;
- (void)setupAddressBarField;
- (void)setAddressFieldFocusVisible:(BOOL)visible;
- (void)addressCapsuleClicked:(NSClickGestureRecognizer *)gesture;
@end

// NSTextField subclass used for the address field so the capsule ring can
// follow the field's real focus state. The controlTextDidBeginEditing:
// delegate callback proved unreliable for signaling focus; becomeFirstResponder
// and resignFirstResponder cover clicks, Tab-key navigation and programmatic
// makeFirstResponder: alike.
@interface WLAddressTextField : NSTextField
@end

@implementation WLAddressTextField

- (BOOL)becomeFirstResponder
{
    BOOL ok = [super becomeFirstResponder];
    if (ok) {
        [[WLMainFrameController sharedInstance] setAddressFieldFocusVisible:YES];
    }
    return ok;
}

- (BOOL)resignFirstResponder
{
    BOOL ok = [super resignFirstResponder];
    if (ok) {
        [[WLMainFrameController sharedInstance] setAddressFieldFocusVisible:NO];
    }
    return ok;
}

@end

@implementation WLMainFrameController
@synthesize tabView = _tabView;

SYNTHESIZE_SINGLETON_FOR_CLASS(WLMainFrameController)

- (void)awakeFromNib {
    // Register URL
    [[NSAppleEventManager sharedAppleEventManager] setEventHandler:self andSelector:@selector(getUrl:withReplyEvent:) forEventClass:kInternetEventClass andEventID:kAEGetURL];
    
    NSArray *observeKeys = @[@"shouldSmoothFonts", @"showHiddenText", @"messageCount", @"cellWidth", @"cellHeight", @"cellSize",
                             @"chineseFontName", @"chineseFontSize", @"chineseFontPaddingLeft", @"chineseFontPaddingBottom",
                             @"englishFontName", @"englishFontSize", @"englishFontPaddingLeft", @"englishFontPaddingBottom", 
                             @"colorBlack", @"colorBlackHilite", @"colorRed", @"colorRedHilite", @"colorGreen", @"colorGreenHilite",
                             @"colorYellow", @"colorYellowHilite", @"colorBlue", @"colorBlueHilite", @"colorMagenta", @"colorMagentaHilite", 
                             @"colorCyan", @"colorCyanHilite", @"colorWhite", @"colorWhiteHilite", @"colorBG", @"colorBGHilite"];
    for (NSString *key in observeKeys)
        [[WLGlobalConfig sharedInstance] addObserver:self
                                          forKeyPath:key
                                             options:(NSKeyValueObservingOptionOld | NSKeyValueObservingOptionNew) 
                                             context:nil];
    
    [self initializeTabControl];
    // Trigger the KVO to update the information properly.
    [WLGlobalConfig sharedInstance].showsHiddenText = [WLGlobalConfig sharedInstance].showsHiddenText;
    [WLGlobalConfig sharedInstance].cellWidth = [WLGlobalConfig sharedInstance].cellWidth;
    
    //[_mainWindow setHasShadow:YES];
    [_mainWindow setOpaque:YES];
    _mainWindow.backgroundColor = NSColor.windowBackgroundColor;
    
    [_mainWindow setFrameAutosaveName:@"wellyMainWindowFrame"];
    
    // Safari-like unified toolbar: restyle the MainMenu.xib toolbar at runtime.
    [self setupUnifiedToolbar];

    [NSTimer scheduledTimerWithTimeInterval:30 target:self selector:@selector(antiIdle:) userInfo:nil repeats:YES];
    
    // Set up color panel
    [[NSUserDefaults standardUserDefaults] setObject:@"1Welly" forKey:@"NSColorPickerPageableNameListDefaults"];
    WLGlobalConfig *config = [WLGlobalConfig sharedInstance];
    NSColorPanel *colorPanel = [NSColorPanel sharedColorPanel];
    colorPanel.mode = NSColorListModeColorPanel;
    NSColorList *colorList = [[NSColorList alloc] initWithName:@"Welly"];
    [colorList insertColor:config.colorBlack key:NSLocalizedString(@"Black", @"Color") atIndex:0];
    [colorList insertColor:config.colorRed key:NSLocalizedString(@"Red", @"Color") atIndex:1];
    [colorList insertColor:config.colorGreen key:NSLocalizedString(@"Green", @"Color") atIndex:2];
    [colorList insertColor:config.colorYellow key:NSLocalizedString(@"Yellow", @"Color") atIndex:3];
    [colorList insertColor:config.colorBlue key:NSLocalizedString(@"Blue", @"Color") atIndex:4];
    [colorList insertColor:config.colorMagenta key:NSLocalizedString(@"Magenta", @"Color") atIndex:5];
    [colorList insertColor:config.colorCyan key:NSLocalizedString(@"Cyan", @"Color") atIndex:6];
    [colorList insertColor:config.colorWhite key:NSLocalizedString(@"White", @"Color") atIndex:7];
    [colorList insertColor:config.colorBlackHilite key:NSLocalizedString(@"BlackHilite", @"Color") atIndex:8];
    [colorList insertColor:config.colorRedHilite key:NSLocalizedString(@"RedHilite", @"Color") atIndex:9];
    [colorList insertColor:config.colorGreenHilite key:NSLocalizedString(@"GreenHilite", @"Color") atIndex:10];
    [colorList insertColor:config.colorYellowHilite key:NSLocalizedString(@"YellowHilite", @"Color") atIndex:11];
    [colorList insertColor:config.colorBlueHilite key:NSLocalizedString(@"BlueHilite", @"Color") atIndex:12];
    [colorList insertColor:config.colorMagentaHilite key:NSLocalizedString(@"MagentaHilite", @"Color") atIndex:13];
    [colorList insertColor:config.colorCyanHilite key:NSLocalizedString(@"CyanHilite", @"Color") atIndex:14];
    [colorList insertColor:config.colorWhiteHilite key:NSLocalizedString(@"WhiteHilite", @"Color") atIndex:15];
    [colorPanel attachColorList:colorList];
    [colorPanel setShowsAlpha:YES];
    
    // restore connections
    if ([[NSUserDefaults standardUserDefaults] boolForKey:WLRestoreConnectionKeyName]) 
        [self loadLastConnections];
    
    // Ask window to receive mouseMoved
    [_mainWindow setAcceptsMouseMovedEvents:YES];
}

#pragma mark -
#pragma mark Update Menus
- (void)updateEncodingMenu {
    // update encoding menu status
    NSMenu *m = _encodingMenuItem.submenu;
    for (int i = 0; i < m.numberOfItems; i++) {
        NSMenuItem *item = [m itemAtIndex:i];
        item.state = NSOffState;
    }
    if (!_tabView.frontMostTerminal)
        return;
    WLEncoding currentEncoding = _tabView.frontMostTerminal.encoding;
    if (currentEncoding == WLBig5Encoding)
        [m itemAtIndex:1].state = NSOnState;
    if (currentEncoding == WLGBKEncoding)
        [m itemAtIndex:0].state = NSOnState;
}

- (void)updateSitesMenuWithSites:(NSArray *)sites {
    // Update Sites Menus
    NSInteger total = _sitesMenu.submenu.numberOfItems;
    NSInteger i = total - 1;
    // search the last seperator from the bottom
    for (; i > 0; i--)
    if ([_sitesMenu.submenu itemAtIndex:i].separatorItem)
        break;
    
    // then remove all menuitems below it, since we need to refresh the site menus
    ++i;
    for (NSInteger j = i; j < total; j++) {
        [_sitesMenu.submenu removeItemAtIndex:i];
    }
    
    // Now add items of site one by one
    for (WLSite *s in sites) {
        NSMenuItem *menuItem = [[NSMenuItem alloc] initWithTitle:s.name ?: @"" action:@selector(openSiteMenu:) keyEquivalent:@""];
        menuItem.representedObject = s;
        [_sitesMenu.submenu addItem:menuItem];
    }	
}

- (void)sitesDidChanged:(NSArray *)sitesAfterChange {
    [self updateSitesMenuWithSites:sitesAfterChange];
}

- (void)antiIdle:(NSTimer *)timer {
    if (![[NSUserDefaults standardUserDefaults] boolForKey:@"AntiIdle"]) 
        return;
    NSArray *a = _tabView.tabViewItems;
    for (NSTabViewItem *item in a) {
        WLConnection *connection = item.identifier;
        if ([connection isKindOfClass:[WLConnection class]] &&
            connection.isConnected &&
            connection.lastTouchDate &&
            [[NSDate date] timeIntervalSinceDate:connection.lastTouchDate] >= 59) {
            // unsigned char msg[] = {0x1B, 'O', 'A', 0x1B, 'O', 'B'};
            unsigned char msg[] = {0x1B, '[', 's', 0x1B, '[', 'u'};
            [connection sendBytes:msg length:6];
        }
    }
}

- (void)newConnectionWithSite:(WLSite *)site {
    @autoreleasepool {
        
        WLConnection *connection = [[WLConnection alloc] initWithSite:site];
        
        [_tabView newTabWithConnection:connection label:site.name];
        // didSelectTabViewItem: does not fire when a tab is inserted, so the
        // address field used to stay empty after restoring or opening a site.
        [_addressBar setStringValue:(site.address ?: @"")];
        // Set the view to be focused.
        [_mainWindow makeFirstResponder:_tabView.frontMostView];
        
        [self updateEncodingMenu];
        [_detectDoubleByteButton setState:site.shouldDetectDoubleByte ? NSOnState : NSOffState];
        _detectDoubleByteMenuItem.state = site.shouldDetectDoubleByte ? NSOnState : NSOffState;
        [_autoReplyButton setState:site.shouldAutoReply ? NSOnState : NSOffState];
        _autoReplyMenuItem.state = site.shouldAutoReply ? NSOnState : NSOffState;
        [_mouseButton setState:site.shouldEnableMouse ? NSOnState : NSOffState];
        _mouseMenuItem.state = site.shouldEnableMouse ? NSOnState : NSOffState;
    }
}

#pragma mark -
#pragma mark KVO
- (void)observeValueForKeyPath:(NSString *)keyPath
                      ofObject:(id)object
                        change:(NSDictionary *)change
                       context:(void *)context {
    if ([keyPath isEqualToString:@"showHiddenText"]) {
        if ([WLGlobalConfig sharedInstance].showsHiddenText) 
            _showHiddenTextMenuItem.state = NSOnState;
        else
            _showHiddenTextMenuItem.state = NSOffState;        
    } else if ([keyPath isEqualToString:@"messageCount"]) {
        NSDockTile *dockTile = NSApp.dockTile;
        if ([WLGlobalConfig sharedInstance].messageCount == 0) {
            [dockTile setBadgeLabel:nil];
        } else {
            dockTile.badgeLabel = [NSString stringWithFormat:@"%ld", (long)[WLGlobalConfig sharedInstance].messageCount];
        }
        [dockTile display];
    } else if ([keyPath isEqualToString:@"shouldSmoothFonts"]) {
    } else if ([keyPath hasPrefix:@"cell"]) {
        WLGlobalConfig *config = [WLGlobalConfig sharedInstance];
        NSRect r = _mainWindow.frame;
        CGFloat topLeftCorner = r.origin.y + r.size.height;
        
        CGFloat shift = 0.0;
        
        // Calculate the toolbar height
        shift = NSHeight(_mainWindow.frame) - NSHeight(_mainWindow.contentView.frame) + 22;
        
        r.size.width = config.cellWidth * config.column;
        r.size.height = config.cellHeight * config.row + shift;
        r.origin.y = topLeftCorner - r.size.height;
        [_mainWindow setFrame:r display:YES animate:NO];
        
        // Leave the task of resizing subviews to autoresizing
        //NSRect tabRect = [_tabBarControl frame];
        //tabRect.size.width = r.size.width;
        //[_tabBarControl setFrame:tabRect];
    } else if ([keyPath hasPrefix:@"chineseFont"] || [keyPath hasPrefix:@"englishFont"] || [keyPath hasPrefix:@"color"]) {
        [[WLGlobalConfig sharedInstance] refreshFont];
    }
}

#pragma mark -
#pragma mark User Defaults
- (void)loadLastConnections {
    NSArray *a = [[NSUserDefaults standardUserDefaults] arrayForKey:@"LastConnections"];
    for (NSDictionary *d in a) {
        [self newConnectionWithSite:[WLSite siteWithDictionary:d]];
    }    
}

- (void)saveLastConnections {
    NSInteger tabNumber = _tabView.numberOfTabViewItems;
    NSInteger i;
    NSMutableArray *a = [NSMutableArray array];
    for (i = 0; i < tabNumber; i++) {
        id connection = [_tabView tabViewItemAtIndex:i].identifier;
        if ([connection isKindOfClass:[WLConnection class]] && ![connection site].dummy) // not empty tab
            [a addObject:[[connection site] dictionaryOfSite]];
    }
    [[NSUserDefaults standardUserDefaults] setObject:a forKey:@"LastConnections"];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

#pragma mark -
#pragma mark Actions
- (IBAction)toggleDetectDoubleByte:(id)sender {
    BOOL ddb = [sender state];
    if ([sender isKindOfClass:[NSMenuItem class]])
        ddb = !ddb;
    _tabView.frontMostConnection.site.shouldDetectDoubleByte = ddb;
    [_detectDoubleByteButton setState:(ddb ? NSOnState : NSOffState)];
    _detectDoubleByteMenuItem.state = (ddb ? NSOnState : NSOffState);
}

- (IBAction)toggleAutoReply:(id)sender {
    BOOL ar = [sender state];
    if ([sender isKindOfClass: [NSMenuItem class]])
        ar = !ar;
    // set the state of the button and menuitem
    [_autoReplyButton setState: ar ? NSOnState : NSOffState];
    _autoReplyMenuItem.state = ar ? NSOnState : NSOffState;
    if (!ar && ar != _tabView.frontMostConnection.site.shouldAutoReply) {
        // when user is to close auto reply, 
        if (_tabView.frontMostConnection.messageDelegate.unreadCount > 0) {
            // we should inform him with the unread messages
            [_tabView.frontMostConnection.messageDelegate showUnreadMessagesOnTextView:_unreadMessageTextView];
            [_messageWindow makeKeyAndOrderFront:self];
        }
    }
    
    _tabView.frontMostConnection.site.shouldAutoReply = ar;
}

- (IBAction)toggleMouseAction:(id)sender {
    if (!_tabView.frontMostConnection)
        return;
    
    BOOL state = [sender state];
    if ([sender isKindOfClass:[NSMenuItem class]])
        state = !state;
    [_mouseButton setState:(state ? NSOnState : NSOffState)];
    _mouseMenuItem.state = state ? NSOnState : NSOffState;
    
    _tabView.frontMostConnection.site.shouldEnableMouse = state;
    
    // Post a notification to inform observers the site has changed the mouse enable preference
    [[NSNotificationCenter defaultCenter] postNotificationName:WLNotificationSiteDidChangeShouldEnableMouse
                                                        object:self];
}

- (IBAction)toggleShowsHiddenText:(id)sender {
    BOOL show = ([sender state] == NSOnState);
    if ([sender isKindOfClass:[NSMenuItem class]]) {
        show = !show;
    }
    
    _showHiddenTextMenuItem.state = show;
    [WLGlobalConfig sharedInstance].showsHiddenText = show;
}

- (IBAction)closeMessageWindow:(id)sender {
    [_messageWindow orderOut: self];
}

- (IBAction)setEncoding:(id)sender {
    if (_tabView.frontMostConnection) {
        WLEncoding encoding = WLGBKEncoding;
        if ([[sender title] rangeOfString:@"GBK"].location != NSNotFound)
            encoding = WLGBKEncoding;
        if ([[sender title] rangeOfString:@"Big5"].location != NSNotFound)
            encoding = WLBig5Encoding;
        
        _tabView.frontMostConnection.site.encoding = encoding;
        [[NSNotificationCenter defaultCenter] postNotificationName:WLNotificationSiteDidChangeEncoding 
                                                            object:self];
        [self updateEncodingMenu];
    }
}

- (IBAction)connectLocation:(id)sender {
    [sender abortEditing];
    [_tabView.window makeFirstResponder:_tabView];
    BOOL ssh = NO;
    
    NSString *name = [sender stringValue];
    if ([name.lowercaseString hasPrefix:@"ssh://"] || [name.lowercaseString hasPrefix:@"ssh1://"]  || [name.lowercaseString hasPrefix:@"ssh2://"])
        ssh = YES;
    // name = [name substringFromIndex: 6];
    if ([name.lowercaseString hasPrefix:@"telnet://"])
        name = [name substringFromIndex: 9];
    if ([name.lowercaseString hasPrefix:@"bbs://"])
        name = [name substringFromIndex: 6];
    
    NSMutableArray *matchedSites = [NSMutableArray array];
    WLSite *s;
    NSArray *sites = [WLSitesPanelController sites];
    
    if ([name rangeOfString:@"."].location != NSNotFound) { /* Normal address */        
        for (WLSite *site in sites) 
            if ([site.address rangeOfString:name].location != NSNotFound && !(ssh ^ ([site.address hasPrefix:@"ssh://"] || [site.address hasPrefix:@"ssh1://"] || [site.address hasPrefix:@"ssh2://"])))
                [matchedSites addObject:site];
        if (matchedSites.count > 0) {
            [matchedSites sortUsingDescriptors:@[[[NSSortDescriptor alloc] initWithKey:@"address.length" ascending:YES]]];
            s = [matchedSites[0] copy];
        } else {
            s = [WLSite site];
            s.address = name;
            s.name = name;
        }
    } else { /* Short Address? */
        for (WLSite *site in sites) 
            if ([site.name rangeOfString:name].location != NSNotFound) 
                [matchedSites addObject:site];
        [matchedSites sortUsingDescriptors: @[[[NSSortDescriptor alloc] initWithKey:@"name.length" ascending:YES]]];
        if (matchedSites.count == 0) {
            for (WLSite *site in sites) 
                if ([site.address rangeOfString:name].location != NSNotFound)
                    [matchedSites addObject:site];
            [matchedSites sortUsingDescriptors:@[[[NSSortDescriptor alloc] initWithKey:@"address.length" ascending:YES]]];
        } 
        if (matchedSites.count > 0) {
            s = [matchedSites[0] copy];
        } else {
            s = [WLSite site];
            s.address = [sender stringValue];
            s.name = name;
        }
    }
    [self newConnectionWithSite:s];
    [sender setStringValue:s.address];
}

- (IBAction)openLocation:(id)sender {
    [_mainWindow makeFirstResponder:_addressBar];
}

- (IBAction)openSitePanel:(id)sender {
    [[WLSitesPanelController sharedInstance] openSitesPanelInWindow:_mainWindow];
}

- (IBAction)addCurrentSite:(id)sender {
    if (_tabView.numberOfTabViewItems == 0) return;
    NSString *address = _tabView.frontMostConnection.site.address;
    
    for (WLSite *s in [WLSitesPanelController sites])
        if ([s.address isEqualToString:address]) 
            return;
    
    WLSite *site = _tabView.frontMostConnection.site;
    [[WLSitesPanelController sharedInstance] openSitesPanelInWindow:_mainWindow 
                                                         andAddSite:site];
}

- (IBAction)openEmoticonsPanel:(id)sender {
    [[WLEmoticonsPanelController sharedInstance] openEmoticonsPanel];
}

// Open compose panel
- (IBAction)openComposePanel:(id)sender {
    if ([_tabView.frontMostView conformsToProtocol:@protocol(NSTextInputClient)])
        [[WLComposePanelController sharedInstance] openComposePanelInWindow:_mainWindow 
                                                                    forView:(NSView <NSTextInputClient>*)_tabView.frontMostView];
}

// Download Post
- (IBAction)downloadPost:(id)sender {
    [[WLPostDownloadDelegate sharedInstance] beginPostDownloadInWindow:_mainWindow 
                                                           forTerminal:_tabView.frontMostTerminal];
}

- (BOOL)shouldReconnect {
    if (!_tabView.frontMostConnection.isConnected) return YES;
    if (![[NSUserDefaults standardUserDefaults] boolForKey:WLConfirmOnCloseEnabledKeyName]) return YES;
    NSBeginAlertSheet(NSLocalizedString(@"Are you sure you want to reconnect?", @"Sheet Title"), 
                      NSLocalizedString(@"Confirm", @"Default Button"), 
                      NSLocalizedString(@"Cancel", @"Cancel Button"), 
                      nil, 
                      _mainWindow, self, 
                      @selector(confirmSheetDidEnd:returnCode:contextInfo:), 
                      @selector(confirmSheetDidDismiss:returnCode:contextInfo:), 
                      nil, 
                      NSLocalizedString(@"The connection is still alive. If you reconnect, the current connection will be lost. Do you want to reconnect anyway?", @"Sheet Message"));
    return NO;
}

- (void)confirmReconnect:(NSWindow *)sheet 
              returnCode:(int)returnCode 
             contextInfo:(void *)contextInfo {
    if (returnCode == NSAlertDefaultReturn) {
        [_tabView.frontMostConnection reconnect];
    }
}

- (IBAction)reconnect:(id)sender {
    if (!_tabView.frontMostConnection.isConnected || ![[NSUserDefaults standardUserDefaults] boolForKey:WLConfirmOnCloseEnabledKeyName]) {
        [_tabView.frontMostConnection reconnect];
        return;
    }
    NSBeginAlertSheet(NSLocalizedString(@"Are you sure you want to reconnect?", @"Sheet Title"), 
                      NSLocalizedString(@"Confirm", @"Default Button"), 
                      NSLocalizedString(@"Cancel", @"Cancel Button"), 
                      nil, 
                      _mainWindow, self, 
                      @selector(confirmReconnect:returnCode:contextInfo:), 
                      nil, 
                      nil, 
                      NSLocalizedString(@"The connection is still alive. If you reconnect, the current connection will be lost. Do you want to reconnect anyway?", @"Sheet Message"));
    return;	
}

- (IBAction)openSiteMenu:(id)sender {
    WLSite *s = [sender representedObject];
    [self newConnectionWithSite:s];
}

- (IBAction)openPreferencesWindow:(id)sender {
    [[DBPrefsWindowController sharedPrefsWindowController] showWindow:nil];
}

#pragma mark -
#pragma mark Application Delegation
- (BOOL)validateAction:(SEL)action {
    if (action == @selector(addCurrentSite:) ||
        action == @selector(reconnect:) ||
        action == @selector(setEncoding:)) {
        if (!_tabView.frontMostConnection ||
            (_tabView.frontMostConnection.site).dummy)
            return NO;
    } else if (action == @selector(selectNextTab:) ||
               action == @selector(selectPrevTab:)) {
        if (_tabView.numberOfTabViewItems == 0)
            return NO;
    } else if (action == @selector(toggleMouseAction:) ||
               action == @selector(downloadPost:) ||
               action == @selector(openComposePanel:)) {
        if (!_tabView.frontMostConnection ||
            !_tabView.frontMostConnection.isConnected) {
            return NO;
        }
    } else if (action == @selector(increaseFontSize:) ||
               action == @selector(decreaseFontSize:)) {
        if (self.inFullScreenMode)
            return NO;
    }
    
    return YES;
}

#pragma mark - Toolbar

// Toolbar item identifiers from MainMenu.xib (implicitItemIdentifier). Item
// labels are localized at runtime via MainMenu.strings, so these stable,
// locale-independent identifiers are used as lookup keys below.
static NSString *const kWellyToolbarSitesItem       = @"7953CAC6-DC4D-41BB-83E0-CE03467AB4CC";
static NSString *const kWellyToolbarAddressItem     = @"05966687-5F23-47E3-B508-E2541AC0DE11";
static NSString *const kWellyToolbarAddItem         = @"555803AF-8D9A-43AB-8B7B-B6D57B41522F";
static NSString *const kWellyToolbarConnectItem     = @"67DD75FD-4809-4D58-9BE7-61AE89E4E6FC";
static NSString *const kWellyToolbarEmoticonsItem   = @"DC4B72A9-7BA2-406A-8B68-E8EBF9D918AE";
static NSString *const kWellyToolbarFullTextItem    = @"7BB02DC8-443E-4253-A65F-3ADDC3C94613";
static NSString *const kWellyToolbarWriterItem      = @"821F261F-3C77-4669-8A1A-950DB20CED3C";
static NSString *const kWellyToolbarAntiIdleItem    = @"7B9B3D76-7332-4EB9-A104-D37311A16A5C";
static NSString *const kWellyToolbarShowHiddenItem  = @"665E2CFD-FAF4-4EDC-A867-5CBD55F9E2F4";
static NSString *const kWellyToolbarMouseItem       = @"132C5B0F-8509-4119-AE57-09A6F0DB55F0";
static NSString *const kWellyToolbarDoubleBytesItem = @"D98269FF-0B86-4E2E-BB9D-A2F53CD45289";
static NSString *const kWellyToolbarAutoReplyItem   = @"23A0A597-93F4-41FE-946C-E22EFACE5154";

// Restyle the MainMenu.xib toolbar at runtime into a Safari-like unified
// toolbar: items share the title bar row with the window controls, the window
// title is hidden, and every item is icon-only with uniform sizing. Legacy NS
// template images and mismatched symbols are replaced with SF Symbols rendered
// at a common size; item labels (already localized via MainMenu.strings) are
// reused as tooltips now that the icons stand alone.
- (void)setupUnifiedToolbar
{
    NSWindow *window = _mainWindow;
    NSToolbar *toolbar = window.toolbar;
    if (toolbar == nil)
        return;

    window.toolbarStyle = NSWindowToolbarStyleUnified;
    window.titleVisibility = NSWindowTitleHidden;
    toolbar.displayMode = NSToolbarDisplayModeIconOnly;

    NSDictionary<NSString *, NSString *> *symbolNames = @{
        kWellyToolbarSitesItem:       @"globe",
        kWellyToolbarAddItem:         @"plus",
        kWellyToolbarConnectItem:     @"arrow.clockwise",
        kWellyToolbarEmoticonsItem:   @"face.smiling",
        kWellyToolbarFullTextItem:    @"square.and.arrow.down",
        kWellyToolbarWriterItem:      @"square.and.pencil",
        kWellyToolbarAntiIdleItem:    @"moon.zzz",
        kWellyToolbarShowHiddenItem:  @"eye",
        kWellyToolbarMouseItem:       @"hand.point.up.left",
        kWellyToolbarDoubleBytesItem: @"01.square",
        kWellyToolbarAutoReplyItem:   @"arrowshape.turn.up.left",
    };
    // One-shot buttons that must not keep the stale "on" state baked into the xib.
    NSSet<NSString *> *oneShotItemIdentifiers = [NSSet setWithObjects:
        kWellyToolbarSitesItem,
        kWellyToolbarEmoticonsItem,
        kWellyToolbarFullTextItem,
        kWellyToolbarWriterItem, nil];

    NSImageSymbolConfiguration *symbolConfiguration =
        [NSImageSymbolConfiguration configurationWithPointSize:15 weight:NSFontWeightRegular];
    const NSSize itemSize = NSMakeSize(30, 28);

    for (NSToolbarItem *item in toolbar.items) {
        if (item.label.length > 0)
            item.toolTip = item.label;

        if (![item.view isKindOfClass:[NSButton class]])
            continue;

        NSButton *button = (NSButton *)item.view;
        button.bezelStyle = NSBezelStyleToolbar;
        button.imagePosition = NSImageOnly;

        NSString *symbolName = symbolNames[item.itemIdentifier];
        if (symbolName != nil) {
            NSImage *symbol = [NSImage imageWithSystemSymbolName:symbolName
                                          accessibilityDescription:item.label];
            button.image = [symbol imageWithSymbolConfiguration:symbolConfiguration];
            item.image = button.image;
        }

        if ([oneShotItemIdentifiers containsObject:item.itemIdentifier])
            button.state = NSOffState;

        // Uniform item sizing via constraints (minSize/maxSize are deprecated).
        button.translatesAutoresizingMaskIntoConstraints = NO;
        button.frame = NSMakeRect(0, 0, itemSize.width, itemSize.height);
        [NSLayoutConstraint activateConstraints:@[
            [button.widthAnchor constraintEqualToConstant:itemSize.width],
            [button.heightAnchor constraintEqualToConstant:itemSize.height],
        ]];
    }

    [self setupAddressBarField];
}

// Places the address field on a Liquid Glass capsule background (SwiftUI
// glassEffect via WLLAddressGlassView, macOS 26+) so it matches the glass
// toolbar buttons around it. The plain field is a sibling layered above the
// glass view, so its text is never covered by the effect. A capsule-shaped
// accent ring drawn on the container marks focus, like Safari's URL bar.
- (void)setupAddressBarField
{
    NSToolbarItem *addressItem = nil;
    for (NSToolbarItem *item in _mainWindow.toolbar.items) {
        if ([item.itemIdentifier isEqualToString:kWellyToolbarAddressItem]) {
            addressItem = item;
            break;
        }
    }
    if (addressItem == nil || ![addressItem.view isKindOfClass:[NSTextField class]])
        return;

    NSTextField *oldField = (NSTextField *)addressItem.view;
    // Replace the xib-loaded field with the focus-tracking subclass. The
    // class cannot be swapped in place with object_setClass(): NSToolbarItem
    // keeps KVO observations on its view, and changing the class would
    // corrupt them (crash in -[NSToolbarItem _forceSetView:]). Create a new
    // field instead, copy the properties resolved at nib-load time (the
    // localized placeholder among them) and rewire the references.
    WLAddressTextField *field = [[WLAddressTextField alloc] initWithFrame:oldField.frame];
    field.placeholderString = oldField.placeholderString;
    field.stringValue = oldField.stringValue;
    field.editable = oldField.editable;
    field.selectable = oldField.selectable;
    field.cell.font = oldField.cell.font;
    field.cell.alignment = oldField.cell.alignment;
    field.toolTip = oldField.toolTip;
    field.target = oldField.target;
    field.action = oldField.action;
    field.nextKeyView = oldField.nextKeyView;
    field.delegate = self;
    field.bezeled = NO;
    field.drawsBackground = NO;
    // The default focus ring would be a rectangle around the bare field; a
    // capsule ring is drawn on the container instead.
    field.focusRingType = NSFocusRingTypeNone;
    _addressBar = field;
    _mainWindow.initialFirstResponder = field;

    // The system toolbar draws its button group pills 36pt tall, and the
    // SwiftUI glass renders exactly at the hosted view's bounds (measured),
    // so a 4pt vertical oversize on the 28pt container yields the 36pt
    // capsule. The field sits above the glass in the plain container,
    // centered. The 310pt width leaves room for the placeholder text.
    NSView *container = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 310, 28)];
    container.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [container.widthAnchor constraintEqualToConstant:310],
        [container.heightAnchor constraintEqualToConstant:28],
    ]];

    NSView *glass = [WLLAddressGlassView makeView];
    [container addSubview:glass];

    // Capsule-shaped accent ring tracing the visible 36pt capsule while the
    // field is being edited, like Safari's focused URL bar.
    NSView *ring = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 36, 36)];
    ring.translatesAutoresizingMaskIntoConstraints = NO;
    ring.wantsLayer = YES;
    ring.layer.cornerRadius = 18;
    ring.layer.borderWidth = 0;
    ring.layer.borderColor = [NSColor controlAccentColor].CGColor;
    [container addSubview:ring];
    _addressFieldContentView = ring;

    addressItem.view = container;
    field.translatesAutoresizingMaskIntoConstraints = NO;
    [container addSubview:field];
    [NSLayoutConstraint activateConstraints:@[
        [glass.leadingAnchor constraintEqualToAnchor:container.leadingAnchor],
        [glass.trailingAnchor constraintEqualToAnchor:container.trailingAnchor],
        [glass.topAnchor constraintEqualToAnchor:container.topAnchor constant:-4],
        [glass.bottomAnchor constraintEqualToAnchor:container.bottomAnchor constant:4],
        [ring.leadingAnchor constraintEqualToAnchor:container.leadingAnchor],
        [ring.trailingAnchor constraintEqualToAnchor:container.trailingAnchor],
        [ring.topAnchor constraintEqualToAnchor:container.topAnchor constant:-4],
        [ring.bottomAnchor constraintEqualToAnchor:container.bottomAnchor constant:4],
        [field.centerYAnchor constraintEqualToAnchor:container.centerYAnchor],
        [field.leadingAnchor constraintEqualToAnchor:container.leadingAnchor constant:16],
        [field.trailingAnchor constraintEqualToAnchor:container.trailingAnchor constant:-16],
    ]];

    // Clicking anywhere on the capsule focuses the field, like Safari's URL
    // bar. The field itself handles clicks on its text area; the ring and
    // the glass cover the rest of the capsule and forward clicks to it.
    NSClickGestureRecognizer *ringTap =
        [[NSClickGestureRecognizer alloc] initWithTarget:self
                                                  action:@selector(addressCapsuleClicked:)];
    [ring addGestureRecognizer:ringTap];
    NSClickGestureRecognizer *glassTap =
        [[NSClickGestureRecognizer alloc] initWithTarget:self
                                                  action:@selector(addressCapsuleClicked:)];
    [glass addGestureRecognizer:glassTap];
}

// Toggles the capsule-shaped accent ring drawn around the address capsule
// while the field is being edited, matching Safari's focused URL bar.
- (void)setAddressFieldFocusVisible:(BOOL)visible
{
    if (_addressFieldContentView == nil)
        return;
    _addressFieldContentView.layer.borderWidth = visible ? 3 : 0;
}

- (void)controlTextDidBeginEditing:(NSNotification *)notification
{
    [self setAddressFieldFocusVisible:YES];
}

- (void)controlTextDidEndEditing:(NSNotification *)notification
{
    [self setAddressFieldFocusVisible:NO];
}

- (void)addressCapsuleClicked:(NSClickGestureRecognizer *)gesture
{
    [_mainWindow makeFirstResponder:_addressBar];
}

- (BOOL)validateToolbarItem:(NSToolbarItem *)theItem {
    // TODO: this is not working. We need to set the toolbar items' enable or not manually.
    return [self validateAction:theItem.action];
}

- (BOOL)validateMenuItem:(NSMenuItem *)menuItem {
    return [self validateAction:menuItem.action];
}

- (BOOL)applicationShouldHandleReopen:(id)s 
                    hasVisibleWindows:(BOOL)b {
    [_mainWindow makeKeyAndOrderFront:self];
    return NO;
} 

- (NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication *)sender {
    // Exit from full screen mode if necessary
    if (self.inFullScreenMode) {
        [_mainWindow toggleFullScreen:self];
    }
    
    if ([[NSUserDefaults standardUserDefaults] boolForKey:WLRestoreConnectionKeyName]) 
        [self saveLastConnections];
    
    if (![[NSUserDefaults standardUserDefaults] boolForKey:WLConfirmOnCloseEnabledKeyName]) 
        return YES;
    
    NSInteger tabNumber = _tabView.numberOfTabViewItems;
    NSInteger connectedConnection = 0;
    for (NSInteger i = 0; i < tabNumber; i++) {
        id connection = [_tabView tabViewItemAtIndex:i].identifier;
        if ([connection isKindOfClass:[WLConnection class]] && [connection isConnected])
            ++connectedConnection;
    }
    if (connectedConnection == 0) return YES;
    NSBeginAlertSheet(NSLocalizedString(@"Are you sure you want to quit Welly?", @"Sheet Title"), 
                      NSLocalizedString(@"Quit", @"Default Button"), 
                      NSLocalizedString(@"Cancel", @"Cancel Button"), 
                      nil, 
                      _mainWindow,
                      self, 
                      @selector(confirmSheetDidEnd:returnCode:contextInfo:), 
                      @selector(confirmSheetDidDismiss:returnCode:contextInfo:), nil,
                      NSLocalizedString(@"There are %ld tabs open in Welly. Do you want to quit anyway?", @"Sheet Message"),
                      (long)connectedConnection);
    return NSTerminateLater;
}

- (void)confirmSheetDidEnd:(NSWindow *)sheet 
                returnCode:(int)returnCode 
               contextInfo:(void *)contextInfo {
    [[NSUserDefaults standardUserDefaults] synchronize];
    [NSApp replyToApplicationShouldTerminate:(returnCode == NSAlertDefaultReturn)];
}

- (void)confirmSheetDidDismiss:(NSWindow *)sheet
                    returnCode:(int)returnCode 
                   contextInfo:(void *)contextInfo {
    [[NSUserDefaults standardUserDefaults] synchronize];
    [NSApp replyToApplicationShouldTerminate:(returnCode == NSAlertDefaultReturn)];
}

- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)sender {
    return YES;
}

- (void)applicationWillTerminate:(NSNotification *)notification {
    NSInteger tabNumber = _tabView.numberOfTabViewItems;
    for (NSInteger i = 0; i < tabNumber; i++) {
        id connection = [_tabView tabViewItemAtIndex:i].identifier;
        if ([connection isKindOfClass:[WLConnection class]])
            [connection close];
    }
}

#pragma mark -
#pragma mark Window Delegation
- (void)windowDidBecomeKey:(NSNotification *)notification {
    // TODO:[_telnetView deactivateMouseForKeying];
    _closeWindowMenuItem.keyEquivalentModifierMask = NSCommandKeyMask|NSShiftKeyMask;
    _closeTabMenuItem.keyEquivalent = @"w";
}

- (void)windowDidResignKey:(NSNotification *)notification {
    _closeWindowMenuItem.keyEquivalentModifierMask = NSCommandKeyMask;
    _closeTabMenuItem.keyEquivalent = @"";
}

- (void)getUrl:(NSAppleEventDescriptor *)event 
withReplyEvent:(NSAppleEventDescriptor *)replyEvent {
    NSString *url = [event paramDescriptorForKeyword:keyDirectObject].stringValue;
    // now you can create an NSURL and grab the necessary parts
    if ([url.lowercaseString hasPrefix:@"bbs://"])
        url = [url substringFromIndex:6];
    [_addressBar setStringValue:url];
    [self connectLocation:_addressBar];
}


#pragma mark -
#pragma mark For View Menu
// Here is an example to the newly designed full screen module with a customized processor
// A "processor" here will resize the NSViews and do some necessary work before full
// screen
- (IBAction)increaseFontSize:(id)sender {
    [_tabView increaseFontSize:sender];
}

- (IBAction)decreaseFontSize:(id)sender {
    [_tabView decreaseFontSize:sender];
}

#pragma mark -
#pragma mark For restore settings
- (IBAction)restoreSettings:(id)sender {
    NSAlert *alert = [NSAlert alertWithMessageText:NSLocalizedString(@"Are you sure you want to restore all your font settings?", @"Sheet Title")
                                     defaultButton:NSLocalizedString(@"Confirm", @"Default Button")
                                   alternateButton:NSLocalizedString(@"Cancel", @"Cancel Button")
                                       otherButton:nil
                         informativeTextWithFormat:NSLocalizedString(@"If you proceed, you will lost all your current font settings for Welly, and this operation is only encouraged when your font settings are missing. Are you sure you want to continue?", @"Sheet Message")];
    if ([alert runModal] != NSAlertDefaultReturn)
        return;
    
    // Set the font settings
    [[WLGlobalConfig sharedInstance] restoreSettings];
    [_mainWindow center];
}

@end
