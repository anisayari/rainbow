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

    /// Build one snapshot for the discovery and, if applicable, the finish.
    /// The caller can keep using the old value until this snapshot is saved.
    func recording(_ name: String, among targets: [String], at timestamp: Date) -> ScoreEntry? {
        guard let start = startDate, finishDate == nil, targets.contains(name),
            !(objects ?? []).contains(where: { $0.name == name }) else {
            return nil
        }
        var result = self
        let date = max(timestamp, start)
        result.objects = (objects ?? []) + [ObjectEntry(name: name, timestamp: date)]
        if result.hasFoundAll(targets) {
            result.finishDate = date
        }
        return result
    }

    /// Compare local progress independently of the asynchronous server ID.
    func matchesProgress(of previous: ScoreEntry) -> Bool {
        guard deviceIdentifier == previous.deviceIdentifier, username == previous.username,
            startDate == previous.startDate, finishDate == previous.finishDate else {
            return false
        }
        func ordered(_ entries: [ObjectEntry]?) -> [ObjectEntry] {
            return (entries ?? []).sorted {
                $0.name == $1.name ? $0.timestamp < $1.timestamp : $0.name < $1.name
            }
        }
        return ordered(objects).elementsEqual(ordered(previous.objects)) {
            $0.name == $1.name && $0.timestamp == $1.timestamp
        }
    }

    /// The registration response may arrive after play has already started.
    func registering(_ identifier: String, for request: ScoreEntry) -> ScoreEntry? {
        guard !identifier.isEmpty, id == nil, request.id == nil,
            deviceIdentifier != nil, deviceIdentifier == request.deviceIdentifier,
            username == request.username else {
            return nil
        }
        var result = self
        result.id = identifier
        return result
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
