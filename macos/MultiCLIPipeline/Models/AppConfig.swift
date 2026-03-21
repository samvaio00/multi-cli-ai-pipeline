import Foundation

/// Central configuration — no hardcoded paths or addresses.
/// Values come from environment variables, bundle info, or sensible dynamic defaults.
enum AppConfig {
    /// Backend host. Defaults to localhost.
    static var backendHost: String {
        ProcessInfo.processInfo.environment["PIPELINE_BACKEND_HOST"] ?? "127.0.0.1"
    }

    /// Backend port. Defaults to 8000.
    static var backendPort: String {
        ProcessInfo.processInfo.environment["PIPELINE_BACKEND_PORT"] ?? "8000"
    }

    /// Full backend base URL.
    static var backendBaseURL: String {
        "http://\(backendHost):\(backendPort)"
    }

    /// Resolves the project root directory containing `app/main.py`.
    /// Does NOT prompt the user — returns nil if not found.
    static var projectRoot: String? {
        // 1. Explicit env var
        if let envRoot = ProcessInfo.processInfo.environment["PIPELINE_PROJECT_ROOT"],
           isProjectRoot(envRoot) {
            saveBreadcrumb(envRoot)
            return envRoot
        }

        // 2. Saved breadcrumb from a prior launch
        if let saved = loadBreadcrumb(), isProjectRoot(saved) {
            return saved
        }

        // 3. Walk up from the app bundle
        if let bundleRoot = walkUp(from: Bundle.main.bundleURL) {
            saveBreadcrumb(bundleRoot)
            return bundleRoot
        }

        // 4. Walk up from cwd
        let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        if let cwdRoot = walkUp(from: cwd) {
            saveBreadcrumb(cwdRoot)
            return cwdRoot
        }

        return nil
    }

    static func isProjectRoot(_ path: String) -> Bool {
        FileManager.default.fileExists(atPath: "\(path)/app/main.py")
    }

    static func saveBreadcrumb(_ path: String) {
        try? path.write(to: breadcrumbURL, atomically: true, encoding: .utf8)
    }

    /// Walk up the directory tree looking for `app/main.py`.
    private static func walkUp(from start: URL) -> String? {
        var url = start
        for _ in 0..<10 {
            url = url.deletingLastPathComponent()
            if isProjectRoot(url.path) {
                return url.path
            }
        }
        return nil
    }

    // MARK: - Breadcrumb persistence

    private static var breadcrumbURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("MultiCLIPipeline")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("project_root.txt")
    }

    private static func loadBreadcrumb() -> String? {
        try? String(contentsOf: breadcrumbURL, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
