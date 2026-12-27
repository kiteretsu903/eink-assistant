import AppKit
import Security

@MainActor
enum Installer {
    static func needsInstallation(_ source: URL) throws -> Bool {
        if source.pathComponents.contains("AppTranslocation") { return true }
        guard source.path.hasPrefix("/Volumes/") else { return false }
        return try source.resourceValues(forKeys: [.volumeIsReadOnlyKey]).volumeIsReadOnly == true
    }

    static func install() async throws {
        let source = Bundle.main.bundleURL
        let directory = URL(fileURLWithPath: "/Applications", isDirectory: true)
        let target = directory.appendingPathComponent("E-Ink Assistant.app", isDirectory: true)
        let files = FileManager.default
        let identifier = Bundle.main.bundleIdentifier!
        let version = Bundle.main.infoDictionary!["CFBundleVersion"] as! String
        let exists = files.fileExists(atPath: target.path)
        if exists {
            let attributes = try files.attributesOfItem(atPath: target.path)
            guard attributes[.type] as? FileAttributeType == .typeDirectory,
                  let installed = Bundle(url: target), installed.bundleIdentifier == identifier,
                  let current = installed.infoDictionary?["CFBundleVersion"] as? String else {
                throw CocoaError(.fileReadCorruptFile, userInfo: [NSFilePathErrorKey: target.path])
            }
            if current.compare(version, options: .numeric) == .orderedDescending {
                let alert = NSAlert()
                alert.messageText = "E-Ink Assistant \(current) is already installed."
                alert.informativeText = "This disk image contains an older version (\(version))."
                alert.addButton(withTitle: "Open Installed Version")
                alert.addButton(withTitle: "Replace with Older Version")
                alert.addButton(withTitle: "Cancel")
                switch alert.runModal() {
                case .alertFirstButtonReturn: return try await open(target, newInstance: false)
                case .alertSecondButtonReturn: break
                default: return
                }
            }
        }
        guard files.isWritableFile(atPath: directory.path),
              !exists || files.isWritableFile(atPath: target.path) else {
            throw CocoaError(.fileWriteNoPermission, userInfo: [NSFilePathErrorKey: target.path])
        }

        let staging = try files.url(for: .itemReplacementDirectory, in: .userDomainMask,
                                    appropriateFor: target, create: true)
        defer { try? files.removeItem(at: staging) }
        let copy = staging.appendingPathComponent(target.lastPathComponent)
        try files.copyItem(at: source, to: copy)
        try validate(copy, identifier: identifier, version: version)

        for app in NSRunningApplication.runningApplications(withBundleIdentifier: identifier)
            where app.bundleURL?.standardizedFileURL.path == target.path {
            guard app.terminate() else { throw CocoaError(.executableLoad, userInfo: [NSFilePathErrorKey: target.path]) }
            let deadline = ContinuousClock.now + .seconds(10)
            while !app.isTerminated {
                guard ContinuousClock.now < deadline else { throw POSIXError(.ETIMEDOUT) }
                try await Task.sleep(for: .milliseconds(100))
            }
        }

        // Both directories are on the same volume. An exchange leaves the old app in staging.
        let flags = exists ? RENAME_SWAP : RENAME_EXCL
        guard renamex_np(copy.path, target.path, UInt32(flags)) == 0 else {
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
        }
        try await open(target, newInstance: true)
    }

    static func validate(_ copy: URL, identifier: String, version: String) throws {
        var running: SecStaticCode?
        var requirement: SecRequirement?
        var staged: SecStaticCode?
        let flags = SecCSFlags()
        guard let bundle = Bundle(url: copy), bundle.bundleIdentifier == identifier,
              bundle.infoDictionary?["CFBundleVersion"] as? String == version,
              let executable = bundle.executableURL, FileManager.default.isExecutableFile(atPath: executable.path),
              SecStaticCodeCreateWithPath(Bundle.main.bundleURL as CFURL, flags, &running) == errSecSuccess, let running,
              SecCodeCopyDesignatedRequirement(running, flags, &requirement) == errSecSuccess, let requirement,
              SecStaticCodeCreateWithPath(copy as CFURL, flags, &staged) == errSecSuccess, let staged,
              SecStaticCodeCheckValidity(staged, flags, requirement) == errSecSuccess else {
            throw CocoaError(.executableLoad, userInfo: [NSFilePathErrorKey: copy.path])
        }
    }

    private static func open(_ target: URL, newInstance: Bool) async throws {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = newInstance
        _ = try await NSWorkspace.shared.openApplication(at: target, configuration: configuration)
    }
}
