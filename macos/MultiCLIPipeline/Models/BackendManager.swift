import Foundation
import os

/// Manages the FastAPI backend as a child process of the macOS app.
/// Starts on launch, stops on quit. No terminal needed.
final class BackendManager {
    static let shared = BackendManager()
    private var process: Process?
    private let logger = Logger(subsystem: "com.multicli.pipeline", category: "backend")

    func start() {
        guard process == nil else { return }

        guard let root = AppConfig.projectRoot else {
            logger.error("Cannot find project root (no app/main.py found). Set PIPELINE_PROJECT_ROOT env var.")
            return
        }

        let host = AppConfig.backendHost
        let port = AppConfig.backendPort

        let venvPython = "\(root)/.venv/bin/python"
        let brewPython3 = "/opt/homebrew/bin/python3"
        let usrPython3 = "/usr/local/bin/python3"
        let systemPython = "/usr/bin/python3"
        let pythonPath = [venvPython, brewPython3, usrPython3, systemPython]
            .first { FileManager.default.fileExists(atPath: $0) } ?? "python3"

        logger.info("Starting backend: \(pythonPath) -m uvicorn app.main:app --host \(host) --port \(port)")

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: pythonPath)
        proc.arguments = ["-m", "uvicorn", "app.main:app", "--host", host, "--port", port]
        proc.currentDirectoryURL = URL(fileURLWithPath: root)

        // Inherit environment so CLI tools in PATH are found
        var env = ProcessInfo.processInfo.environment
        let venvBin = "\(root)/.venv/bin"
        if let path = env["PATH"] {
            // Prepend venv bin + common Homebrew paths
            env["PATH"] = [venvBin, "/opt/homebrew/bin", "/usr/local/bin", path].joined(separator: ":")
        }
        proc.environment = env

        // Log files in the project's data/ dir
        let logDir = "\(root)/data"
        try? FileManager.default.createDirectory(atPath: logDir, withIntermediateDirectories: true)

        func logHandle(_ name: String) -> FileHandle? {
            let path = "\(logDir)/\(name)"
            if !FileManager.default.fileExists(atPath: path) {
                FileManager.default.createFile(atPath: path, contents: nil)
            }
            return FileHandle(forWritingAtPath: path)
        }
        proc.standardOutput = logHandle("backend_stdout.log")
        proc.standardError = logHandle("backend_stderr.log")

        proc.terminationHandler = { [weak self] p in
            self?.logger.info("Backend exited with code \(p.terminationStatus)")
            self?.process = nil
        }

        do {
            try proc.run()
            process = proc
            logger.info("Backend started (pid \(proc.processIdentifier))")
        } catch {
            logger.error("Failed to start backend: \(error.localizedDescription)")
        }
    }

    func stop() {
        guard let proc = process, proc.isRunning else { return }
        logger.info("Stopping backend (pid \(proc.processIdentifier))")
        proc.terminate()
        process = nil
    }
}
