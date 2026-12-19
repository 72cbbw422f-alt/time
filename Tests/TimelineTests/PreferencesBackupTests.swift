import XCTest
@testable import Timeline

final class PreferencesBackupTests: XCTestCase {
    func testBackupRoundTripsAllPreferences() throws {
        let original = TimelinePreferencesBackup(
            appearance: TimelineAppearance.dark.rawValue,
            hiddenCalendarIdentifiers: ["calendar-b", "calendar-a"],
            defaultCalendarIdentifier: "calendar-default",
            defaultReminderListIdentifier: "reminders-default",
            reminderNotificationsEnabled: true,
            eventNotificationsEnabled: true,
            eventLeadTimeMinutes: 30
        )

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(original)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let restored = try decoder.decode(TimelinePreferencesBackup.self, from: data)

        try restored.validate()
        XCTAssertEqual(restored.schemaVersion, TimelinePreferencesBackup.currentSchemaVersion)
        XCTAssertEqual(restored.appearance, TimelineAppearance.dark.rawValue)
        XCTAssertEqual(restored.hiddenCalendarIdentifiers, ["calendar-b", "calendar-a"])
        XCTAssertEqual(restored.defaultCalendarIdentifier, "calendar-default")
        XCTAssertEqual(restored.defaultReminderListIdentifier, "reminders-default")
        XCTAssertTrue(restored.reminderNotificationsEnabled)
        XCTAssertTrue(restored.eventNotificationsEnabled)
        XCTAssertEqual(restored.eventLeadTimeMinutes, 30)
    }

    func testRejectsUnsupportedSchemaVersion() throws {
        let data = try encodedBackup(overriding: ["schemaVersion": 99])
        let backup = try decoder().decode(TimelinePreferencesBackup.self, from: data)
        XCTAssertThrowsError(try backup.validate())
    }

    func testRejectsUnknownAppearance() throws {
        let data = try encodedBackup(overriding: ["appearance": "neon"])
        let backup = try decoder().decode(TimelinePreferencesBackup.self, from: data)
        XCTAssertThrowsError(try backup.validate())
    }

    func testRejectsUnsupportedEventLeadTime() throws {
        let data = try encodedBackup(overriding: ["eventLeadTimeMinutes": 7])
        let backup = try decoder().decode(TimelinePreferencesBackup.self, from: data)
        XCTAssertThrowsError(try backup.validate())
    }

    func testRejectsEmptyCalendarIdentifier() throws {
        let data = try encodedBackup(overriding: ["hiddenCalendarIdentifiers": ["calendar-a", "  "]])
        let backup = try decoder().decode(TimelinePreferencesBackup.self, from: data)
        XCTAssertThrowsError(try backup.validate())
    }

    func testRejectsDuplicateCalendarIdentifiers() throws {
        let data = try encodedBackup(overriding: ["hiddenCalendarIdentifiers": ["calendar-a", "calendar-a"]])
        let backup = try decoder().decode(TimelinePreferencesBackup.self, from: data)
        XCTAssertThrowsError(try backup.validate())
    }

    func testRejectsEmptyDefaultIdentifiers() throws {
        let data = try encodedBackup(overriding: ["defaultCalendarIdentifier": ""])
        let backup = try decoder().decode(TimelinePreferencesBackup.self, from: data)
        XCTAssertThrowsError(try backup.validate())
    }

    func testRejectsExcessiveCalendarIdentifierCount() throws {
        let identifiers = (0..<501).map { "calendar-\($0)" }
        let data = try encodedBackup(overriding: ["hiddenCalendarIdentifiers": identifiers])
        let backup = try decoder().decode(TimelinePreferencesBackup.self, from: data)
        XCTAssertThrowsError(try backup.validate())
    }

    func testRejectsOversizedCalendarIdentifier() throws {
        let data = try encodedBackup(overriding: ["hiddenCalendarIdentifiers": [String(repeating: "a", count: 513)]])
        let backup = try decoder().decode(TimelinePreferencesBackup.self, from: data)
        XCTAssertThrowsError(try backup.validate())
    }

    func testRejectsOversizedDefaultReminderListIdentifier() throws {
        let data = try encodedBackup(overriding: ["defaultReminderListIdentifier": String(repeating: "r", count: 513)])
        let backup = try decoder().decode(TimelinePreferencesBackup.self, from: data)
        XCTAssertThrowsError(try backup.validate())
    }

    func testAcceptsMaximumIdentifierLength() throws {
        let identifier = String(repeating: "x", count: 512)
        let data = try encodedBackup(overriding: [
            "hiddenCalendarIdentifiers": [identifier],
            "defaultCalendarIdentifier": identifier,
            "defaultReminderListIdentifier": identifier
        ])
        let backup = try decoder().decode(TimelinePreferencesBackup.self, from: data)
        XCTAssertNoThrow(try backup.validate())
    }

    private func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    private func encodedBackup(overriding values: [String: Any]) throws -> Data {
        var object: [String: Any] = [
            "schemaVersion": TimelinePreferencesBackup.currentSchemaVersion,
            "exportedAt": ISO8601DateFormatter().string(from: Date(timeIntervalSince1970: 1_800_000_000)),
            "appearance": TimelineAppearance.system.rawValue,
            "hiddenCalendarIdentifiers": [],
            "defaultCalendarIdentifier": NSNull(),
            "defaultReminderListIdentifier": NSNull(),
            "reminderNotificationsEnabled": false,
            "eventNotificationsEnabled": false,
            "eventLeadTimeMinutes": 15
        ]
        values.forEach { object[$0.key] = $0.value }
        return try JSONSerialization.data(withJSONObject: object)
    }
}
