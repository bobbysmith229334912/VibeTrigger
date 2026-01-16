//
//  ProximitySetting.swift
//  VibeTrigger
//
//  Created by Bobby Smith on 1/15/26.
//

enum ProximitySetting: String, CaseIterable, Identifiable, Codable {
    case near
    case medium
    case far

    var id: String { rawValue }

    var rssiThreshold: Int {
        switch self {
        case .near: return -60       // Very close
        case .medium: return -70     // Mid range
        case .far: return -85        // Any detection
        }
    }
}
