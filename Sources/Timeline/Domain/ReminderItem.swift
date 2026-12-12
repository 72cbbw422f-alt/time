import Foundation

struct ReminderItem: Identifiable, Hashable {
    let id: String
    let title: String
    let notes: String?
    let dueDate: Date?
    let hasTime: Bool
    let listTitle: String
    let listIdentifier: String
    let priority: Int
    let isCompleted: Bool
}
