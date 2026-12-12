//
//  ScoreEntry.swift
//  rainbow
//
//  Created by David Okun IBM on 5/1/18.
//  Copyright © 2018 IBM. All rights reserved.
//

import Foundation

struct ObjectEntry: Codable {
    var name: String
    var timestamp: Date
}

struct ScoreEntry: Codable {
    //swiftlint:disable identifier_name
    var id: String?
    var username: String
    var startDate: Date?
    var finishDate: Date?
    var deviceIdentifier: String?
    var avatarImage: Data?
    var objects: [ObjectEntry]?
    var totalTime: Double?
}

extension ScoreEntry {
    func hasFoundAll(_ targets: [String]) -> Bool {
        let found = Set((objects ?? []).map { $0.name })
        return !targets.isEmpty && Set(targets).isSubset(of: found)
    }
}

/// Require the same object on five successive high-confidence frames.
struct DetectionStreak {
    private var label: String?
    private var count = 0

    mutating func record(_ candidate: String) -> Bool {
        count = label == candidate ? count + 1 : 1
        label = candidate
        if count == 5 {
            reset()
            return true
        }
        return false
    }

    mutating func reset() {
        label = nil
        count = 0
    }
}
