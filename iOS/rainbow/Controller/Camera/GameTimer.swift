//
//  GameTimer.swift
//  rainbow
//
//  Created by David Okun IBM on 5/13/18.
//  Copyright © 2018 IBM. All rights reserved.
//

import Foundation

class GameTimer {
    private static func components(from start: Date, to end: Date) -> (Int, Int, Int) {
        let elapsed = end.timeIntervalSince(start)
        guard elapsed > 0, let total = Int(exactly: elapsed.rounded(.down)) else {
            return (0, 0, 0)
        }
        return (total / 3600, total / 60 % 60, total % 60)
    }

    static func getTimeElapsedString(for entry: ScoreEntry?, now: Date = Date()) -> String {
        guard let start = entry?.startDate else {
            return "Time Elapsed\n00:00:00"
        }
        let (hours, minutes, seconds) = components(from: start, to: entry?.finishDate ?? now)
        let clock = [hours, minutes, seconds]
            .map { $0 < 10 ? "0\($0)" : String($0) }
            .joined(separator: ":")
        return "Time Elapsed\n\(clock)"
    }

    static func getTimeFoundString(startDate: Date, objectTimestamp: Date) -> String {
        let (hours, minutes, seconds) = components(from: startDate, to: objectTimestamp)
        let units = [(hours, "hour"), (minutes, "minute"), (seconds, "second")]
        let parts = units.filter { $0.0 > 0 }.map { count, name in
            return "\(count) \(name)" + (count == 1 ? "" : "s")
        }
        return parts.isEmpty ? "0 seconds" : parts.joined(separator: ", ")
    }
}
