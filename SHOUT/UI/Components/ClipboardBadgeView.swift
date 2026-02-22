//
//  ClipboardBadgeView.swift
//  SHOUT
//
//  "Copied!" toast badge shown briefly after auto-copy to clipboard.
//

internal import SwiftUI

struct ClipboardBadgeView: View {
    var body: some View {
        Label("Copied!", systemImage: "checkmark.circle.fill")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.green.opacity(0.85))
            .clipShape(Capsule())
    }
}
