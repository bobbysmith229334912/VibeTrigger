//
//  UserDefaults+Extensions.swift
//  VibeTrigger
//
//  Created by Bobby Smith on 1/15/26.
//

import Foundation

extension UserDefaults {

    private var friendsKey: String { "savedFriends" }
    private var proximityKey: String { "proximitySetting" }

    func saveFriends(_ friends: [Friend]) {
        if let encoded = try? JSONEncoder().encode(friends) {
            set(encoded, forKey: friendsKey)
        }
    }

    func loadFriends() -> [Friend] {
        guard let data = data(forKey: friendsKey),
              let decoded = try? JSONDecoder().decode([Friend].self, from: data)
        else { return [] }
        return decoded
    }

    func saveProximitySetting(_ setting: ProximitySetting) {
        set(setting.rawValue, forKey: proximityKey)
    }

    func loadProximitySetting() -> ProximitySetting {
        let raw = string(forKey: proximityKey) ?? ProximitySetting.medium.rawValue
        return ProximitySetting(rawValue: raw) ?? .medium
    }
}
