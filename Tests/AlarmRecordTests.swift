import XCTest
@testable import Daybreak

final class AlarmRecordTests: XCTestCase {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        return c
    }

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    func testOneTimeAlarmBeforeTime() {
        let alarm = AlarmRecord(hour: 7, minute: 30)
        XCTAssertEqual(alarm.nextFire(after: date(29, 6), calendar: calendar), date(29, 7, 30))
    }

    func testOneTimeAlarmAfterTime() {
        let alarm = AlarmRecord(hour: 7, minute: 30)
        XCTAssertEqual(alarm.nextFire(after: date(29, 8), calendar: calendar), date(30, 7, 30))
    }

    func testWeeklySelectionRollsToNextWeek() {
        let alarm = AlarmRecord(hour: 6, minute: 30, days: [.monday])
        let expected = calendar.date(from: DateComponents(year: 2027, month: 1, day: 4, hour: 6, minute: 30))!
        XCTAssertEqual(alarm.nextFire(after: date(29, 9), calendar: calendar), expected)
    }

    func testRepeatsAndBlankLabel() {
        let alarm = AlarmRecord(label: "  ", days: [.monday, .tuesday, .wednesday, .thursday, .friday])
        XCTAssertEqual(alarm.repeatDescription, "Weekdays")
        XCTAssertEqual(alarm.displayLabel, "Alarm")
    }

    func testPersistenceRoundTrip() throws {
        let original = AlarmRecord(hour: 5, minute: 15, label: "Morning", days: [.monday, .friday], snoozeMinutes: 5)
        let data = try JSONEncoder().encode(original)
        XCTAssertEqual(try JSONDecoder().decode(AlarmRecord.self, from: data), original)
    }
}

extension AlarmRecordTests {
    func testYouTubeLinkNormalization() {
        let id = "AbCdEf123_-"
        let canonical = "https://www.youtube.com/watch?v=\(id)"
        let examples = [
            "https://youtu.be/\(id)?si=example",
            "https://m.youtube.com/watch?v=\(id)&t=5",
            "https://www.youtube.com/shorts/\(id)",
            "https://www.youtube.com/live/\(id)"
        ]
        for link in examples {
            XCTAssertEqual(YouTubeLink.canonicalURL(link)?.absoluteString, canonical)
        }
    }

    func testRejectsInvalidAndSpoofedLinks() {
        for input in [
            "", "https://youtube.com/channel/example", "https://youtu.be/short",
            "https://youtube.com.evil.example/watch?v=AbCdEf123_-",
            "https://www.youtube.com@evil.example/watch?v=AbCdEf123_-",
            "http://www.youtube.com/watch?v=AbCdEf123_-"
        ] {
            XCTAssertNil(YouTubeLink.canonicalURL(input))
        }
    }

    func testOldAlarmStillDecodesWithoutVideoFields() throws {
        let original = AlarmRecord(hour: 7, label: "Legacy alarm")
        let data = try JSONEncoder().encode(original)
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        json.removeValue(forKey: "youtubeLink")
        json.removeValue(forKey: "autoOpenYouTube")
        let legacy = try JSONSerialization.data(withJSONObject: json)
        let decoded = try JSONDecoder().decode(AlarmRecord.self, from: legacy)
        XCTAssertNil(decoded.videoURL)
        XCTAssertEqual(decoded, original)
    }

    func testVideoPreferenceRoundTrip() throws {
        var alarm = AlarmRecord()
        alarm.youtubeLink = "https://youtu.be/AbCdEf123_-"
        XCTAssertTrue(alarm.shouldAutoOpenVideo)
        alarm.autoOpenYouTube = false
        let reloaded = try JSONDecoder().decode(AlarmRecord.self, from: JSONEncoder().encode(alarm))
        XCTAssertNotNil(reloaded.videoURL)
        XCTAssertFalse(reloaded.shouldAutoOpenVideo)
    }
}
