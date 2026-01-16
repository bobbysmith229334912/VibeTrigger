//
//  Friend.swift
//  VibeTrigger
//
//  Created by Bobby Smith on 1/15/26.
//

import Foundation

struct Friend: Identifiable, Codable, Equatable {
    let id: String               // Unique friend ID
    var name: String             // Display name
    var triggerID: String        // BLE Trigger ID
    var proximityAlert: Bool     // Proximity ringtone ON/OFF
    var cityAlert: Bool          // City arrival alert ON/OFF
    var countryAlert: Bool       // Country arrival alert ON/OFF
}
