import SwiftUI
import UIKit

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: alpha)
    }
}

enum SkinUnlock: Hashable {
    case free
    case stars(Int)
    case purchase(String)
}

enum NoteShape: Hashable {
    case pill, diamond, circle, square
}

struct Skin: Identifiable, Hashable {
    let id: String
    let name: String
    let tagline: String
    let unlock: SkinUnlock
    let backgroundTop: UInt32
    let backgroundBottom: UInt32
    let lanes: [UInt32]
    let accent: UInt32
    let shape: NoteShape

    func laneColor(_ lane: Int) -> UIColor { UIColor(hex: lanes[lane % lanes.count]) }
    var accentColor: UIColor { UIColor(hex: accent) }
    var swiftUIColors: [Color] { lanes.map { Color(UIColor(hex: $0)) } }
    var gradient: LinearGradient {
        LinearGradient(colors: [Color(UIColor(hex: backgroundTop)), Color(UIColor(hex: backgroundBottom))],
                       startPoint: .top, endPoint: .bottom)
    }

    static let all: [Skin] = [
        Skin(id: "neon", name: "Neon", tagline: "The classic glow", unlock: .free,
             backgroundTop: 0x0B0820, backgroundBottom: 0x1E0B3A,
             lanes: [0xFF3D9A, 0x3DE1FF, 0x8CFF5A, 0xFFD23D], accent: 0xB57BFF, shape: .pill),
        Skin(id: "mint", name: "Mint", tagline: "Earn 6 stars", unlock: .stars(6),
             backgroundTop: 0x05201C, backgroundBottom: 0x0C3B33,
             lanes: [0x7CFFCB, 0x4FE3B0, 0xA8FFE0, 0x2EC4A0], accent: 0xE6FFF6, shape: .circle),
        Skin(id: "ember", name: "Ember", tagline: "Earn 14 stars", unlock: .stars(14),
             backgroundTop: 0x1A0500, backgroundBottom: 0x3D0F00,
             lanes: [0xFF6A00, 0xFF9E2C, 0xFFC857, 0xFF3B1F], accent: 0xFFE0B0, shape: .diamond),
        Skin(id: "sunset", name: "Sunset Drive", tagline: "Retro-wave dusk", unlock: .purchase(StoreIDs.sunset),
             backgroundTop: 0x2B0F4C, backgroundBottom: 0xF25F5C,
             lanes: [0xFFE066, 0xF25F5C, 0x70C1B3, 0x247BA0], accent: 0xFFE066, shape: .pill),
        Skin(id: "glacier", name: "Glacier", tagline: "Cool, crisp and calm", unlock: .purchase(StoreIDs.glacier),
             backgroundTop: 0x0A1A2F, backgroundBottom: 0x2D6A8F,
             lanes: [0xE0F7FF, 0x9ADCFF, 0x5BC0EB, 0xC3B1FF], accent: 0xFFFFFF, shape: .diamond),
        Skin(id: "arcade", name: "Arcade", tagline: "Chunky pixel blocks", unlock: .purchase(StoreIDs.arcade),
             backgroundTop: 0x000000, backgroundBottom: 0x101030,
             lanes: [0xFF0040, 0x00FF66, 0x00B3FF, 0xFFEE00], accent: 0xFFFFFF, shape: .square),
        Skin(id: "aurora", name: "Aurora", tagline: "Northern lights shimmer", unlock: .purchase(StoreIDs.aurora),
             backgroundTop: 0x020812, backgroundBottom: 0x0B3D2E,
             lanes: [0x6CFFB8, 0x5AB6FF, 0xC77DFF, 0x3DFFE8], accent: 0xD6FFF0, shape: .circle),
    ]

    static func with(id: String) -> Skin { all.first { $0.id == id } ?? all[0] }
}

enum StoreIDs {
    static let sunset = "com.mabram12.tapwave.skin.sunset"
    static let glacier = "com.mabram12.tapwave.skin.glacier"
    static let arcade = "com.mabram12.tapwave.skin.arcade"
    static let aurora = "com.mabram12.tapwave.skin.aurora"
    static let bundle = "com.mabram12.tapwave.skins.all"

    static let all = [sunset, glacier, arcade, aurora, bundle]
}
