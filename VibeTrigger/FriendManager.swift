//
//  FriendManager.swift
//  VibeTrigger
//
//  Created by Bobby Smith on 1/15/26.
//

import Foundation

class FriendManager: ObservableObject {
    @Published var friends: [Friend] {
        didSet { save() }
    }

    @Published var proximitySetting: ProximitySetting {
        didSet { saveProximitySetting() }
    }

    init() {
        self.friends = UserDefaults.standard.loadFriends()
        self.proximitySetting = UserDefaults.standard.loadProximitySetting()
    }

    func addFriend(name: String, triggerID: String) {
        let friend = Friend(
            id: UUID().uuidString,
            name: name,
            triggerID: triggerID,
            proximityAlert: true,
            cityAlert: false,
            countryAlert: false
        )
        friends.append(friend)
    }

    func friendForTriggerID(_ id: String) -> Friend? {
        return friends.first { $0.triggerID == id }
    }

    private func save() {
        UserDefaults.standard.saveFriends(friends)
    }

    private func saveProximitySetting() {
        UserDefaults.standard.saveProximitySetting(proximitySetting)
    }
}
