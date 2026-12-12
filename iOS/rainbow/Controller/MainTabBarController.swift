//
//  MainTabBarController.swift
//  rainbow
//
//  Created by David Okun IBM on 5/15/18.
//  Copyright © 2018 IBM. All rights reserved.
//

import UIKit
import SVProgressHUD

class MainTabBarController: UITabBarController {

    override func viewDidLoad() {
        super.viewDidLoad()
        NotificationCenter.default.addObserver(self, selector: #selector(MainTabBarController.deviceRegistrationComplete(notification:)), name: Notification.Name("viva-ml-device-token-registered"), object: nil)
        SVProgressHUD.show(withStatus: "Preparing WatsonML...")
    }
    
    @objc func deviceRegistrationComplete(notification: Notification) {
        DispatchQueue.main.async {
            guard let deviceID = notification.object as? String else {
                SVProgressHUD.showError(withStatus: "Could not get device identifier")
                return
            }
            do {
                _ = try ScoreEntry.ClientPersistence.get()
                SVProgressHUD.dismiss()
            } catch ClientPersistenceError.noMatchingResults {
                AvatarClient.getRandomAvatar { avatar, error in
                    DispatchQueue.main.async {
                        guard error == nil, let avatar = avatar else {
                            SVProgressHUD.showError(withStatus: "Could not get avatar")
                            return
                        }
                        self.saveNewUser(deviceID: deviceID, avatar: avatar)
                    }
                }
            } catch {
                SVProgressHUD.showError(withStatus: "Could not load your saved score. Please try again.")
            }
        }
    }

    private func saveNewUser(deviceID: String, avatar: UserAvatar) {
        let newEntry = ScoreEntry(id: nil, username: avatar.name, startDate: nil, finishDate: nil,
                                  deviceIdentifier: deviceID, avatarImage: avatar.image, objects: nil, totalTime: nil)
        do {
            try ScoreEntry.ClientPersistence.save(entry: newEntry)
            ScoreEntry.ServerCalls.save(entry: newEntry) { entry, error in
                DispatchQueue.main.async {
                    guard error == nil, let identifier = entry?.id, !identifier.isEmpty else {
                        SVProgressHUD.showError(withStatus: "Couldn't connect to the server - keep playing!")
                        return
                    }
                    do {
                        try ScoreEntry.ClientPersistence.completeRegistration(identifier: identifier, for: newEntry)
                    } catch {
                        SVProgressHUD.showError(withStatus: "Could not link your score. Local progress is unchanged.")
                    }
                }
            }
            SVProgressHUD.showSuccess(withStatus: "Welcome! We have identified you as \(newEntry.username).")
        } catch {
            SVProgressHUD.showError(withStatus: "Could not save your profile. Please try again.")
        }
    }
}
