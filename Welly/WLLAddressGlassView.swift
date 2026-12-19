//
//  WLLAddressGlassView.swift
//  Welly
//
//  Liquid Glass capsule background for the address toolbar field. SwiftUI's
//  glassEffect(_:in:) is the official macOS 26 Liquid Glass API; the plain
//  NSTextField is layered on top of this view by WLMainFrameController so
//  its text always stays above the glass.
//

import SwiftUI

@objc(WLLAddressGlassView)
public final class WLLAddressGlassViewFactory: NSObject {
    @objc public static func makeView() -> NSView {
        let hostingView = NSHostingView(rootView: Color.clear.glassEffect(.regular, in: .capsule))
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        return hostingView
    }
}
