// Display role override: computer monitor vs television.
//
// macOS withholds Night Shift and True Tone from displays it classifies as
// televisions. Marking an e-ink panel as a television is therefore a way to
// keep those color features off it, which matters because both of them shift
// the very tone and color this app is trying to control.
//
// Same mechanism as the standalone script:
//     https://github.com/kiteretsu903/macos-display-role-switcher
//
// Unlike everything else in this app, this writes a system file, needs an
// administrator password, and takes effect after the display is disconnected
// and reconnected. It survives quitting and is deliberately excluded from quit
// cleanup: undoing it also needs a password and another display reconnect.

import Foundation
import CoreGraphics
import IOKit

enum DisplayRole {
    private static let overridesRoot =
        "/Library/Displays/Contents/Resources/Overrides"
    private static let pendingPrefix = "role-reconnect-pending-"
    private static let displayIDPrefix = "role-reconnect-display-id-"

    /// Overrides are keyed by lowercase hex vendor and product ids.
    static func overridePath(for displayID: CGDirectDisplayID) -> String {
        let vendor = String(CGDisplayVendorNumber(displayID), radix: 16)
        let product = String(CGDisplayModelNumber(displayID), radix: 16)
        return "\(overridesRoot)/DisplayVendorID-\(vendor)/DisplayProductID-\(product)"
    }

    /// Any override already present. Read directly, since these files are
    /// world-readable even though writing them needs root.
    static func existingOverride(at url: URL) throws -> [String: Any] {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch CocoaError.fileReadNoSuchFile {
            return [:]
        }
        guard let plist = try PropertyListSerialization.propertyList(
            from: data, format: nil) as? [String: Any] else {
            throw CocoaError(.propertyListReadCorrupt)
        }
        return plist
    }

    /// Whether this display is currently marked as a television.
    ///
    /// An installed override wins because it is the user's chosen state.
    /// Otherwise fall back to the current display-mode classification.
    static func isTelevision(displayID: CGDirectDisplayID) -> Bool {
        if let override = try? existingOverride(at: URL(fileURLWithPath: overridePath(for: displayID))),
           let value = override["DisplayIsTV"] as? Bool {
            return value
        }
        return liveIsTelevision(displayID: displayID) ?? false
    }

    /// The active mode's television-output classification. This is useful as a
    /// fallback when no override exists, but it is not an applied-state signal:
    /// on Apple Silicon macOS can consume `DisplayIsTV` for CoreBrightness while
    /// leaving this mode flag unset.
    static func liveIsTelevision(displayID: CGDirectDisplayID) -> Bool? {
        guard let mode = CGDisplayCopyDisplayMode(displayID) else { return nil }
        return (mode.ioFlags & UInt32(kDisplayModeTelevisionFlag)) != 0
    }

    /// True after this app writes an override and until it observes the display
    /// being added again. macOS exposes no reliable per-display status for
    /// whether CoreBrightness has consumed `DisplayIsTV`, so the app reports the
    /// reconnect action it can observe instead of inventing an applied state.
    static func needsReconnect(displayID: CGDirectDisplayID) -> Bool {
        guard let uuid = displayUUIDString(displayID) else { return false }
        let defaults = UserDefaults.standard
        let pendingKey = pendingPrefix + uuid
        guard defaults.bool(forKey: pendingKey) else { return false }

        // Display IDs normally change across a reconnect. This also clears a
        // pending marker when the reconnect occurred while the app was closed.
        let writtenID = defaults.object(forKey: displayIDPrefix + uuid) as? NSNumber
        if let writtenID, writtenID.uint32Value != displayID {
            clearReconnectNeeded(displayID: displayID)
            return false
        }
        return true
    }

    static func markReconnectNeeded(displayID: CGDirectDisplayID) {
        guard let uuid = displayUUIDString(displayID) else { return }
        let defaults = UserDefaults.standard
        defaults.set(true, forKey: pendingPrefix + uuid)
        defaults.set(Int(displayID), forKey: displayIDPrefix + uuid)
    }

    static func clearReconnectNeeded(displayID: CGDirectDisplayID) {
        guard let uuid = displayUUIDString(displayID) else { return }
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: pendingPrefix + uuid)
        defaults.removeObject(forKey: displayIDPrefix + uuid)
    }

    enum RoleError: Error { case authorizationFailed }

    /// Writes DisplayIsTV into the display's override, preserving every other
    /// key. Custom scaled resolutions in particular live in the same file and
    /// must survive.
    static func setTelevision(_ isTV: Bool, displayID: CGDirectDisplayID) throws {
        let destination = URL(fileURLWithPath: overridePath(for: displayID))
        var plist = try existingOverride(at: destination)
        plist["DisplayIsTV"] = isTV
        // These identify the file's target and are expected to be present.
        plist["DisplayVendorID"] = Int(CGDisplayVendorNumber(displayID))
        plist["DisplayProductID"] = Int(CGDisplayModelNumber(displayID))

        let data = try PropertyListSerialization.data(
            fromPropertyList: plist, format: .xml, options: 0)
        let staging = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try data.write(to: staging, options: .withoutOverwriting)
        defer { try? FileManager.default.removeItem(at: staging) }

        // Pass paths as arguments and let AppleScript quote each shell word.
        let script = """
        on run argv
            set src to quoted form of (item 1 of argv)
            set folder to quoted form of (item 2 of argv)
            set dst to quoted form of (item 3 of argv)
            do shell script "/bin/mkdir -p " & folder & " && /usr/bin/install -S -m 644 " & src & " " & dst with administrator privileges
        end run
        """
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script, staging.path, destination.deletingLastPathComponent().path, destination.path]
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw RoleError.authorizationFailed }
    }
}
