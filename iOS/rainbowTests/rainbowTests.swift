//
//  rainbowTests.swift
//  rainbowTests
//
//  Created by David Okun IBM on 4/30/18.
//  Copyright © 2018 IBM. All rights reserved.
//

import XCTest
@testable import rainbow

class RainbowGameTests: XCTestCase {
    let start = Date(timeIntervalSinceReferenceDate: 1000)

    func entry(objects: [String] = []) -> ScoreEntry {
        return ScoreEntry(id: nil, username: "test", startDate: start,
                          finishDate: nil, deviceIdentifier: nil, avatarImage: nil,
                          objects: objects.map { ObjectEntry(name: $0, timestamp: start) },
                          totalTime: nil)
    }

    func testTimerStopsAtTheFinishDate() {
        var score = entry()
        score.finishDate = start.addingTimeInterval(3601.8)
        XCTAssertEqual(GameTimer.getTimeElapsedString(for: score, now: start.addingTimeInterval(5000)),
                       "Time Elapsed\n01:00:01")
        XCTAssertEqual(GameTimer.getTimeElapsedString(for: nil), "Time Elapsed\n00:00:00")
        XCTAssertEqual(GameTimer.getTimeElapsedString(for: entry(), now: start.addingTimeInterval(-120)),
                       "Time Elapsed\n00:00:00")
    }

    func testDurationIncludesWholeHoursAndPluralizes() {
        func elapsed(_ seconds: TimeInterval) -> String {
            return GameTimer.getTimeFoundString(startDate: start, objectTimestamp: start.addingTimeInterval(seconds))
        }
        XCTAssertEqual(elapsed(-10), "0 seconds")
        XCTAssertEqual(elapsed(1.9), "1 second")
        XCTAssertEqual(elapsed(61), "1 minute, 1 second")
        XCTAssertEqual(elapsed(3600), "1 hour")
        XCTAssertEqual(elapsed(7205), "2 hours, 5 seconds")
        XCTAssertEqual(elapsed(3661), "1 hour, 1 minute, 1 second")
    }

    func testCompletionUsesObjectIdentity() {
        XCTAssertFalse(entry(objects: ["book", "book"]).hasFoundAll(["book", "pen"]))
        XCTAssertFalse(entry(objects: ["book", "cup"]).hasFoundAll(["book", "pen"]))
        XCTAssertFalse(entry().hasFoundAll([]))
        XCTAssertTrue(entry(objects: ["book", "pen", "book"]).hasFoundAll(["pen", "book"]))
    }

    func testDetectionRequiresFiveConsecutiveFramesOfOneObject() {
        var streak = DetectionStreak()
        for label in ["book", "book", "book", "book", "pen", "pen", "pen", "pen"] {
            XCTAssertFalse(streak.record(label))
        }
        streak.reset()
        for _ in 1...4 {
            XCTAssertFalse(streak.record("pen"))
        }
        XCTAssertTrue(streak.record("pen"))
        XCTAssertFalse(streak.record("pen"))
    }

    func testFinalDiscoveryAndFinishUseOneSnapshot() {
        let old = entry(objects: ["book"])
        let now = start.addingTimeInterval(7)
        let updated = old.recording("pen", among: ["pen", "book"], at: now)
        XCTAssertEqual(updated?.finishDate, now)
        XCTAssertEqual(updated?.objects?.last?.timestamp, now)
        XCTAssertEqual(updated?.objects?.map { $0.name }, ["book", "pen"])
        XCTAssertNil(updated?.recording("cup", among: ["cup"], at: now))
        // Retrying after a failed write starts with the original snapshot.
        XCTAssertNil(old.finishDate)
        XCTAssertEqual(old.objects?.count, 1)
        XCTAssertEqual(old.recording("pen", among: ["pen", "book"], at: now)?.finishDate, now)
    }

    func testDiscoveryGuardsAndClockChanges() {
        let game = entry()
        let early = start.addingTimeInterval(-12)
        let next = game.recording("pen", among: ["pen", "book"], at: early)
        XCTAssertNil(next?.finishDate)
        XCTAssertEqual(next?.objects?.first?.timestamp, start)
        XCTAssertNil(next?.recording("pen", among: ["pen", "book"], at: start))
        XCTAssertNil(next?.recording("other", among: ["pen", "book"], at: start))
        var pending = game
        pending.startDate = nil
        XCTAssertNil(pending.recording("pen", among: ["pen"], at: start))
    }

    func testDelayedRegistrationKeepsTheLatestScoreAndCannotReplaceAnId() {
        var request = entry()
        request.deviceIdentifier = "device"
        request.startDate = nil
        var latest = entry(objects: ["pen"])
        latest.deviceIdentifier = request.deviceIdentifier
        latest.finishDate = start.addingTimeInterval(4)
        latest.avatarImage = Data([1, 2, 3])
        let registered = latest.registering("server-id", for: request)
        XCTAssertEqual(registered?.id, "server-id")
        XCTAssertEqual(registered?.startDate, latest.startDate)
        XCTAssertEqual(registered?.finishDate, latest.finishDate)
        XCTAssertEqual(registered?.objects?.first?.name, "pen")
        XCTAssertEqual(registered?.avatarImage, latest.avatarImage)
        XCTAssertNil(registered?.registering("other", for: request))
        XCTAssertNil(latest.registering("", for: request))
        request.username = "other"
        XCTAssertNil(latest.registering("other", for: request))
        request.username = latest.username
        request.deviceIdentifier = "other-device"
        XCTAssertNil(latest.registering("other", for: request))
    }

    func testProgressIgnoresOrderAndRegistrationButDetectsChanges() {
        var old = entry(objects: ["pen", "book"])
        old.deviceIdentifier = "device"
        var latest = old
        latest.id = "id"
        latest.objects?.reverse()
        XCTAssertTrue(latest.matchesProgress(of: old))
        latest.objects?[0].timestamp = start.addingTimeInterval(4)
        XCTAssertFalse(latest.matchesProgress(of: old))
        latest = old
        latest.finishDate = start.addingTimeInterval(60)
        XCTAssertFalse(latest.matchesProgress(of: old))
        latest = old
        latest.deviceIdentifier = "other"
        XCTAssertFalse(latest.matchesProgress(of: old))
        latest = old
        latest.objects?[1].name = "pen"
        XCTAssertFalse(latest.matchesProgress(of: old))
    }

    func testNotificationBodyHandlesBothAlertFormats() {
        XCTAssertEqual(RainbowNotification.body(in: ["aps": ["alert": "message"]]), "message")
        XCTAssertEqual(RainbowNotification.body(in: ["aps": ["alert": ["body": "message"]]]), "message")
        XCTAssertNil(RainbowNotification.body(in: [:]))
        XCTAssertNil(RainbowNotification.body(in: ["aps": ["alert": 0]]))
        XCTAssertNil(RainbowNotification.body(in: ["aps": ["alert": ["body": " "]]]))
    }
}
