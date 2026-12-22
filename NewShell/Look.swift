import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
    static let cream = Color(hex: 0xFBEED8), ink = Color(hex: 0x231A3D), night = Color(hex: 0x0F1A38)
    static let coral = Color(hex: 0xEF7F5F), glow = Color(hex: 0xFFC27A)
    /// Pages are one quiet plum, so the clay pictures carry the colour.
    static let dusk = Color(hex: 0x231A30), panel = Color(hex: 0x33283F), line = Color(hex: 0x4A3D55)
    /// Main buttons: lantern light.
    static let lamp = Color(hex: 0xFFB870)
    static let mist = Color(hex: 0xD8CCC4), dim = Color(hex: 0xB3A5A8), umber = Color(hex: 0x5C5360)
}

extension Font {
    static func display(_ size: CGFloat, _ style: TextStyle = .title) -> Font {
        .custom("Caprasimo-Regular", size: size, relativeTo: style)
    }
}

/// How far it is to the next shell, from 0 to 1.
struct Bar: View {
    let value: Double
    var height: CGFloat = 5
    var track = Color.white.opacity(0.22)

    var body: some View {
        GeometryReader { geo in
            Capsule().fill(track)
            Capsule().fill(Color.glow).frame(width: max(height, geo.size.width * value))
        }
        .frame(height: height).accessibilityHidden(true)
    }
}
