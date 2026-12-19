import Foundation
import SwiftUI
import UniformTypeIdentifiers

struct TimelinePreferencesBackup: Codable {
    static let currentSchemaVersion = 1

    let schemaVersion: Int
    let exportedAt: Date
    let appearance: String
    let hiddenCalendarIdentifiers: [String]
    let defaultCalendarIdentifier: String?
    let defaultReminderListIdentifier: String?
    let reminderNotificationsEnabled: Bool
    let eventNotificationsEnabled: Bool
    let eventLeadTimeMinutes: Int

    init(
        appearance: String,
        hiddenCalendarIdentifiers: [String],
        defaultCalendarIdentifier: String?,
        defaultReminderListIdentifier: String?,
        reminderNotificationsEnabled: Bool,
        eventNotificationsEnabled: Bool,
        eventLeadTimeMinutes: Int
    ) {
        schemaVersion = Self.currentSchemaVersion
        exportedAt = .now
        self.appearance = appearance
        self.hiddenCalendarIdentifiers = hiddenCalendarIdentifiers
        self.defaultCalendarIdentifier = defaultCalendarIdentifier
        self.defaultReminderListIdentifier = defaultReminderListIdentifier
        self.reminderNotificationsEnabled = reminderNotificationsEnabled
        self.eventNotificationsEnabled = eventNotificationsEnabled
        self.eventLeadTimeMinutes = [5, 15, 30, 60].contains(eventLeadTimeMinutes) ? eventLeadTimeMinutes : 15
    }

    func validate() throws {
        guard schemaVersion == Self.currentSchemaVersion else {
            throw BackupError.unsupportedVersion
        }
        guard TimelineAppearance(rawValue: appearance) != nil else {
            throw BackupError.invalidData
        }
        guard [5, 15, 30, 60].contains(eventLeadTimeMinutes) else {
            throw BackupError.invalidData
        }
        guard hiddenCalendarIdentifiers.count <= 500,
              Set(hiddenCalendarIdentifiers).count == hiddenCalendarIdentifiers.count,
              hiddenCalendarIdentifiers.allSatisfy(Self.isValidIdentifier),
              defaultCalendarIdentifier.map(Self.isValidIdentifier) ?? true,
              defaultReminderListIdentifier.map(Self.isValidIdentifier) ?? true else {
            throw BackupError.invalidData
        }
    }

    private static func isValidIdentifier(_ value: String) -> Bool {
        !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && value.count <= 512
    }

    enum BackupError: LocalizedError {
        case unsupportedVersion
        case invalidData

        var errorDescription: String? {
            switch self {
            case .unsupportedVersion:
                "Säkerhetskopian har ett format som den här versionen av TIMELINE inte stöder."
            case .invalidData:
                "Säkerhetskopian innehåller ogiltiga inställningar."
            }
        }
    }
}

struct PreferencesBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    var backup: TimelinePreferencesBackup

    init(backup: TimelinePreferencesBackup) {
        self.backup = backup
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw TimelinePreferencesBackup.BackupError.invalidData
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(TimelinePreferencesBackup.self, from: data)
        try decoded.validate()
        backup = decoded
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(backup)
        return FileWrapper(regularFileWithContents: data)
    }
}
