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
}
