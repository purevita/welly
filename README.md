# Welly

**Note:** This is a personal fork of [ytang/welly](https://github.com/ytang/welly) maintained by [purevita](https://github.com/purevita). See [Changes in this fork](#changes-in-this-fork) below for what's different from upstream.

Welly is a client for terminal BBS (Bulletin Board Systems), such as MITBBS, NewSMTH, PTT, and zixia BBS. It supports Telnet, SSH (Version 1 & 2), and WebSocket.

Welly is optimized for both Macs with Apple silicon and Intel-based Macs.

Compared with generic terminal emulators, Welly has many features specially designed for BBS.

## Features

### Browsing

- You can browse the BBS using the mouse or the touchpad with gestures.
- You can select and copy the text in normal mode or rectangle mode.
- You can take a screenshot of the current page, or download articles in full text.
- You can choose your color palette or use a transparent background.
- You can customize fonts for English and Chinese separately.
- Welly renders fonts smoothly and seamlessly for ASCII art.
- Welly has anti-idle support so that you won't be logged out due to inactivity.
- Welly supports macOS native full-screen mode and Dark Mode.
- Welly supports the Touch Bar on the MacBook Pro.
- Welly can show hidden texts, such as black text on a black background.

### Composing

- You can write articles in rich text, which supports colors, spell-checking, and undo/redo operations.
- If you paste some rich text, Welly can automatically wrap long lines or convert the colors to ANSI escape sequences, so you don't have to memorize them.
- Welly can warn you if you accidentally hit "paste" while not in the composing screen.

### Attachments

- You can preview images within Welly, which also shows the EXIF information.
- You can open attachments and URLs using keyboard shortcuts.

### In-BBS messaging

- Welly notifies you about incoming messages in the macOS notification center.

### Connections

- You can save your password or SSH private key for automatic login.
- You can use HTTP, HTTPS, or SOCKS proxy servers.

## Privacy Policy

We fully respect your privacy. All your data, such as your passwords and bookmarks, are stored locally. Welly, as a BBS client, does not collect any information. However, if you use Welly to connect to a BBS site, you are subject to that BBS site's privacy policy.

## Changes in this fork

- Added "Full to Half" conversion for typed input (View menu and toolbar toggle).
- ANSI color defaults now match the legacy Welly effective palette, unified to sRGB; added a "Restore Defaults" button in Preferences > Colors.
- Fixed a memory leak where every terminal redraw leaked an image buffer via NSImage lockFocus (replaced with a persistent CGBitmapContext).
- Anti-idle keepalive now sends Telnet `IAC DO TIMING-MARK`.
- Fixed menu item checkmark sync and enablement (Show Hidden Text, Anti Idle, Full to Half).
- Fixed black title bar on recent macOS versions (opaque window with the standard window background).
- Removed the IP geolocation feature (IP tooltip, hover highlight box, and the bundled 25.7MB QQWry.dat database).
- Removed the emoticon feature (emoticons panel, menu/toolbar/Touch Bar entries, and the "Save as Emoticon" contextual menu item).
- Redesigned the app icon: deep-teal gradient with a frosted pinned sheet and a slanted `#` glyph (BBS bulletin-board motif); all sizes rendered vector-native.
- Preferences toolbar icons now use SF Symbols (gearshape / terminal / paintpalette), which adapt to light and dark mode automatically. The Fonts tab uses a custom template "A" glyph instead, because the text-based `textformat` symbol renders its sample text localized (e.g. "格式" in Chinese locales).

## Note

Welly is a third-party client that conforms to standard network protocols. Welly is not related to any BBS site.

