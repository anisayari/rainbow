//
//  ScoreEntry+CoreData.swift
//  rainbow
//
//  Created by David Okun IBM on 5/10/18.
//  Copyright © 2018 IBM. All rights reserved.
//

import Foundation
import CoreData
import UIKit
import Dispatch

enum ClientPersistenceError: Error {
    case couldNotFindAppDelegate
    case couldNotCreateEntity
    case couldNotSave
    case couldNotFetchResult
    case noMatchingResults
    case couldNotCastResult
    case entryAlreadyExists
    case uncaughtError(String)
}

fileprivate extension ObjectEntry {
    init?(managedObject: NSManagedObject, deviceIdentifier: String) {
        if deviceIdentifier != managedObject.value(forKey: "deviceIdentifier") as? String {
            return nil
        }
        guard let name = managedObject.value(forKey: "name") as? String else {
            return nil
        }
        guard let timestamp = managedObject.value(forKey: "timestamp") as? Date else {
            return nil
        }
        self.name = name
        self.timestamp = timestamp
    }

    func toManagedObject(description: NSEntityDescription, context: NSManagedObjectContext, deviceIdentifier: String) -> NSManagedObject {
        let managedEntry = NSManagedObject(entity: description, insertInto: context)
        managedEntry.setValue(self.name, forKey: "name")
        managedEntry.setValue(self.timestamp, forKey: "timestamp")
        managedEntry.setValue(deviceIdentifier, forKey: "deviceIdentifier")
        return managedEntry
    }
}

extension ScoreEntry {
    fileprivate init?(managedObject: NSManagedObject, objects: [ObjectEntry]) {
        guard let username = managedObject.value(forKey: "username") as? String else {
            return nil
        }
        guard let deviceIdentifier = managedObject.value(forKey: "deviceIdentifier") as? String else {
            return nil
        }
        if let avatarImageString = managedObject.value(forKey: "avatarImage") as? String {
            self.avatarImage = Data(base64Encoded: avatarImageString)
        } else {
            self.avatarImage = nil
        }
        self.id = managedObject.value(forKey: "id") as? String
        self.startDate = managedObject.value(forKey: "startDate") as? Date
        self.finishDate = managedObject.value(forKey: "finishDate") as? Date
        self.username = username
        self.deviceIdentifier = deviceIdentifier
        self.totalTime = nil
        self.objects = objects.isEmpty ? nil : objects
    }

    fileprivate func toManagedObject(description: NSEntityDescription, context: NSManagedObjectContext) -> NSManagedObject {
        let managedEntry = NSManagedObject(entity: description, insertInto: context)
        managedEntry.setValue(self.id, forKey: "id")
        managedEntry.setValue(self.username, forKey: "username")
        managedEntry.setValue(self.deviceIdentifier, forKey: "deviceIdentifier")
        managedEntry.setValue(self.avatarImage?.base64EncodedString(), forKey: "avatarImage")
        managedEntry.setValue(self.startDate, forKey: "startDate")
        managedEntry.setValue(self.finishDate, forKey: "finishDate")
        return managedEntry
    }

    class ClientPersistence {
        // Use the main queue consistently for UIApplication and Core Data.
        // Each operation owns its context, so a failed save cannot leave
        // pending deletions in the app's viewContext.
        private static func withContext<T>(_ operation: (NSManagedObjectContext) throws -> T) throws -> T {
            if !Thread.isMainThread {
                return try DispatchQueue.main.sync { try withContext(operation) }
            }
            guard let appDelegate = UIApplication.shared.delegate as? AppDelegate else {
                throw ClientPersistenceError.couldNotFindAppDelegate
            }
            let context = NSManagedObjectContext(concurrencyType: .mainQueueConcurrencyType)
            context.persistentStoreCoordinator = appDelegate.persistentContainer.persistentStoreCoordinator
            return try operation(context)
        }

        private static func discoveries(for device: String, in context: NSManagedObjectContext) throws -> [NSManagedObject] {
            let request = NSFetchRequest<NSManagedObject>(entityName: "DataObjectEntry")
            request.predicate = NSPredicate(format: "deviceIdentifier == %@", device)
            return try context.fetch(request)
        }

        private static func score(in context: NSManagedObjectContext, device: String? = nil) throws -> NSManagedObject? {
            let request = NSFetchRequest<NSManagedObject>(entityName: "DataScoreEntry")
            if let device = device {
                request.predicate = NSPredicate(format: "deviceIdentifier == %@", device)
            }
            request.fetchLimit = 2
            let rows = try context.fetch(request)
            guard rows.count <= 1 else {
                throw ClientPersistenceError.entryAlreadyExists
            }
            return rows.first
        }

        private static func snapshot(_ row: NSManagedObject, objects: [NSManagedObject]) throws -> ScoreEntry {
            guard let device = row.value(forKey: "deviceIdentifier") as? String else {
                throw ClientPersistenceError.couldNotCastResult
            }
            let discoveries = try objects.map { object -> ObjectEntry in
                guard let value = ObjectEntry(managedObject: object, deviceIdentifier: device) else {
                    throw ClientPersistenceError.couldNotCastResult
                }
                return value
            }
            guard let entry = ScoreEntry(managedObject: row, objects: discoveries.sorted { $0.timestamp < $1.timestamp }) else {
                throw ClientPersistenceError.couldNotCastResult
            }
            return entry
        }

        static func get() throws -> ScoreEntry {
            return try withContext { context in
                guard let row = try score(in: context) else {
                    throw ClientPersistenceError.noMatchingResults
                }
                guard let device = row.value(forKey: "deviceIdentifier") as? String else {
                    throw ClientPersistenceError.couldNotCastResult
                }
                return try snapshot(row, objects: discoveries(for: device, in: context))
            }
        }

        /// Only attach the returned ID. Never write back the old request body.
        static func completeRegistration(identifier: String, for request: ScoreEntry) throws {
            try withContext { context in
                guard let device = request.deviceIdentifier,
                    let row = try score(in: context, device: device) else {
                    throw ClientPersistenceError.noMatchingResults
                }
                let latest = try snapshot(row, objects: discoveries(for: device, in: context))
                guard let registered = latest.registering(identifier, for: request) else { return }
                row.setValue(registered.id, forKey: "id")
                try context.save()
            }
        }

        /// Stage the replacement and every discovery, then commit exactly once.
        @discardableResult
        static func save(entry: ScoreEntry, replacing previous: ScoreEntry? = nil) throws -> ScoreEntry {
            return try withContext { context in
                guard let device = entry.deviceIdentifier, !device.isEmpty else {
                    throw ClientPersistenceError.couldNotSave
                }
                guard let entity = NSEntityDescription.entity(forEntityName: "DataScoreEntry", in: context),
                    let objectEntity = NSEntityDescription.entity(forEntityName: "DataObjectEntry", in: context) else {
                    throw ClientPersistenceError.couldNotCreateEntity
                }
                let objects = try discoveries(for: device, in: context)
                var updated = entry
                if let row = try score(in: context) {
                    guard row.value(forKey: "deviceIdentifier") as? String == device else {
                        throw ClientPersistenceError.entryAlreadyExists
                    }
                    let latest = try snapshot(row, objects: objects)
                    guard let previous = previous, latest.matchesProgress(of: previous) else {
                        throw ClientPersistenceError.entryAlreadyExists
                    }
                    // Registration can finish while the camera holds a snapshot.
                    updated.id = latest.id
                    for object in objects { context.delete(object) }
                    context.delete(row)
                } else if previous != nil || !objects.isEmpty {
                    throw ClientPersistenceError.noMatchingResults
                }
                _ = updated.toManagedObject(description: entity, context: context)
                for object in updated.objects ?? [] {
                    _ = object.toManagedObject(description: objectEntity, context: context, deviceIdentifier: device)
                }
                try context.save()
                return updated
            }
        }
    }
}
