import UIKit

/// Лёгкая отдача в палец
@MainActor
enum Haptics {
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let soft = UIImpactFeedbackGenerator(style: .soft)
    private static let medium = UIImpactFeedbackGenerator(style: .medium)
    private static let note = UINotificationFeedbackGenerator()
    private static let wheel = UISelectionFeedbackGenerator()
    static func tap() { light.impactOccurred() }
    static func land() { soft.impactOccurred() }
    static func shot() { medium.impactOccurred() }
    static func ok() { note.notificationOccurred(.success) }
    static func click() { wheel.selectionChanged() }
}
