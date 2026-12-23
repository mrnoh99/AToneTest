import SwiftUI

enum Theme {
    static let background = Color(red: 0.035, green: 0.035, blue: 0.045)
    static let card = Color(white: 0.11)
    static let wrong = Color(red: 1, green: 0.38, blue: 0.38)
    static let title = LinearGradient(colors: [Color(red: 0.42, green: 0.6, blue: 1), Color(red: 0.76, green: 0.65, blue: 1)],
                                      startPoint: .leading, endPoint: .trailing)

    /// 초록 → 청록 → 파랑 → 보라 → 분홍.
    static func color(_ index: Int, of count: Int) -> Color {
        let t = Double(index) / Double(max(count - 1, 1))
        return Color(hue: 0.41 + 0.41 * t, saturation: 0.58, brightness: 0.95)
    }

    static func color(for section: Level.Section) -> Color {
        color(Level.Section.allCases.firstIndex(of: section)!, of: Level.Section.allCases.count)
    }
}
