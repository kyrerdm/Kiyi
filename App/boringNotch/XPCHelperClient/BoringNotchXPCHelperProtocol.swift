//
//  BoringNotchXPCHelperProtocol.swift
//  BoringNotchXPCHelper
//
//  Created by Alexander on 2025-11-16.
//

import Foundation

/// The protocol that this service will vend as its API. This protocol will also need to be visible to the process hosting the service.
@objc protocol BoringNotchXPCHelperProtocol {
    func keyboardCleaning(_ command:Int, with reply:@escaping (Int)->Void)
    func matrixScreenSaver(_ snapshot:Data?, artwork:Data?, write:Bool, artworkChanged:Bool, with reply:@escaping (Double)->Void)
    func configureGelgit(_ enabled: Bool, allWindows: Bool, includeFinder: Bool, frontmostPID: Int32, with reply: @escaping (Bool) -> Void)
    func spotifyFavorite(_ track: String, with reply: @escaping (NSNumber?) -> Void)
    func setSpotifyFavorite(_ favorite: Bool, track: String, with reply: @escaping (NSNumber?) -> Void)
    func audioAccessories(with reply: @escaping (String) -> Void)
    func isAccessibilityAuthorized(with reply: @escaping (Bool) -> Void)
    func requestAccessibilityAuthorization()
    func ensureAccessibilityAuthorization(_ promptIfNeeded: Bool, with reply: @escaping (Bool) -> Void)
    // Keyboard backlight / CoreBrightness access (performed by the helper)
    func isKeyboardBrightnessAvailable(with reply: @escaping (Bool) -> Void)
    func currentKeyboardBrightness(with reply: @escaping (NSNumber?) -> Void)
    func setKeyboardBrightness(_ value: Float, with reply: @escaping (Bool) -> Void)
    // Screen brightness access (performed by the helper)
    func isScreenBrightnessAvailable(with reply: @escaping (Bool) -> Void)
    func currentScreenBrightness(with reply: @escaping (NSNumber?) -> Void)
    func setScreenBrightness(_ value: Float, with reply: @escaping (Bool) -> Void)
}

