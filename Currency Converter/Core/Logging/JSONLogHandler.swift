import Foundation
import OSLog

/// JSON-based log handler that outputs structured, machine-readable logs
/// Why JSON: Enables powerful log analysis, alerting, and dashboard creation
final class JSONLogHandler {
    
    // MARK: - Configuration
    
    /// Current log level filter
    /// Why configurable: Allows runtime control of log verbosity
    var logLevel: LogLevel = .info
    
    /// Global metadata applied to all log entries
    /// Why global metadata: Common fields like service name, environment
    var globalMetadata: [String: AnyCodable] = [:]
    
    /// Whether to enable PII scrubbing
    /// Why configurable: Development might need raw data, production must scrub
    var enablePIIScrubbing: Bool = true
    
    /// Whether to forward logs to OSLog for Xcode Console
    /// Why dual output: JSON for analysis, OSLog for development debugging
    var forwardToOSLog: Bool = true
    
    // MARK: - Private Properties
    
    /// OSLog instance for unified logging
    private let osLog = OSLog(subsystem: "com.currencyconverter.app", category: "app")
    
    /// Shared ISO8601 formatter for consistent timestamps
    /// Why shared: DateFormatter creation is expensive
    private let dateFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
    
    /// JSON encoder for log output
    /// Why shared: JSONEncoder setup is expensive
    private let jsonEncoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys] // Deterministic ordering
        return encoder
    }()
    
    /// Log context for correlation IDs
    private let logContext = LogContext.shared
    
    /// Queue for log file operations
    /// Why queue: Prevents blocking main thread during log writes
    private let logQueue = DispatchQueue(label: "com.currencyconverter.logging", qos: .utility)
    
    /// Current log file URL
    /// Why file logging: Persists logs across app launches for debugging
    private var currentLogFileURL: URL?
    
    // MARK: - Initialization
    
    init() {
        setupLogFile()
        setupGlobalMetadata()
    }
    
    // MARK: - Public Logging Methods
    
    /// Log a message with specified level and metadata
    /// - Parameters:
    ///   - level: Log level
    ///   - message: Log message
    ///   - metadata: Additional structured data
    ///   - event: Event name for categorization
    ///   - file: Source file name
    ///   - function: Source function name
    ///   - line: Source line number
    func log(
        level: LogLevel,
        message: String,
        metadata: [String: AnyCodable] = [:],
        event: String? = nil,
        file: String = #file,
        function: String = #function,
        line: UInt = #line
    ) {
        // Filter based on log level
        guard level >= logLevel else { return }
        
        // Build log entry
        let logEntry = buildLogEntry(
            level: level,
            message: message,
            metadata: metadata,
            event: event,
            file: file,
            function: function,
            line: line
        )
        
        // Output logs asynchronously
        logQueue.async { [weak self] in
            self?.outputLogEntry(logEntry, level: level, message: message)
        }
    }
    
    // MARK: - Convenience Methods
    
    func trace(_ message: String, metadata: [String: AnyCodable] = [:], event: String? = nil, file: String = #file, function: String = #function, line: UInt = #line) {
        log(level: .trace, message: message, metadata: metadata, event: event, file: file, function: function, line: line)
    }
    
    func debug(_ message: String, metadata: [String: AnyCodable] = [:], event: String? = nil, file: String = #file, function: String = #function, line: UInt = #line) {
        log(level: .debug, message: message, metadata: metadata, event: event, file: file, function: function, line: line)
    }
    
    func info(_ message: String, metadata: [String: AnyCodable] = [:], event: String? = nil, file: String = #file, function: String = #function, line: UInt = #line) {
        log(level: .info, message: message, metadata: metadata, event: event, file: file, function: function, line: line)
    }
    
    func notice(_ message: String, metadata: [String: AnyCodable] = [:], event: String? = nil, file: String = #file, function: String = #function, line: UInt = #line) {
        log(level: .notice, message: message, metadata: metadata, event: event, file: file, function: function, line: line)
    }
    
    func warning(_ message: String, metadata: [String: AnyCodable] = [:], event: String? = nil, file: String = #file, function: String = #function, line: UInt = #line) {
        log(level: .warning, message: message, metadata: metadata, event: event, file: file, function: function, line: line)
    }
    
    func error(_ message: String, metadata: [String: AnyCodable] = [:], event: String? = nil, file: String = #file, function: String = #function, line: UInt = #line) {
        log(level: .error, message: message, metadata: metadata, event: event, file: file, function: function, line: line)
    }
    
    func critical(_ message: String, metadata: [String: AnyCodable] = [:], event: String? = nil, file: String = #file, function: String = #function, line: UInt = #line) {
        log(level: .critical, message: message, metadata: metadata, event: event, file: file, function: function, line: line)
    }
    
    // MARK: - Private Methods
    
    /// Build a complete log entry following the standard schema
    /// Why standard schema: Consistent structure enables automated processing
    private func buildLogEntry(
        level: LogLevel,
        message: String,
        metadata: [String: AnyCodable],
        event: String?,
        file: String,
        function: String,
        line: UInt
    ) -> [String: AnyCodable] {
        
        // Start with base log entry
        var logEntry: [String: AnyCodable] = [
            "timestamp": AnyCodable(dateFormatter.string(from: Date())),
            "level": AnyCodable(level.stringValue),
            "message": AnyCodable(enablePIIScrubbing ? PIIScrubber.scrubString(message) : message),
            "service": AnyCodable("ios-app"),
            "file": AnyCodable(URL(fileURLWithPath: file).lastPathComponent),
            "function": AnyCodable(function),
            "line": AnyCodable(Int(line)),
            "thread": AnyCodable(logContext.currentThread)
        ]
        
        // Add event name
        if let event = event {
            logEntry["event"] = AnyCodable(event)
        } else {
            // Default event name from function
            logEntry["event"] = AnyCodable(function)
        }
        
        // Add context information
        logEntry["sessionId"] = AnyCodable(logContext.sessionId)
        if let userId = logContext.userId {
            logEntry["userId"] = AnyCodable(userId)
        }
        if let traceId = logContext.traceId {
            logEntry["traceId"] = AnyCodable(traceId)
        }
        
        // Add device and app information (merge directly to avoid nested structures)
        for (key, value) in logContext.deviceInfo {
            logEntry["device_\(key)"] = value
        }
        for (key, value) in logContext.appInfo {
            logEntry["app_\(key)"] = value
        }
        
        // Merge global metadata
        for (key, value) in globalMetadata {
            logEntry[key] = value
        }
        
        // Merge provided metadata (after scrubbing if enabled)
        let processedMetadata = enablePIIScrubbing ? PIIScrubber.scrubMetadata(metadata) : metadata
        for (key, value) in processedMetadata {
            logEntry[key] = value
        }
        
        return logEntry
    }
    
    /// Output log entry to all configured destinations
    /// Why multiple outputs: Development needs console, production needs files
    private func outputLogEntry(_ logEntry: [String: AnyCodable], level: LogLevel, message: String) {
        do {
            // Convert to JSON
            let jsonData = try jsonEncoder.encode(logEntry)
            
            // Write to log file
            writeToLogFile(jsonData)
            
            // Forward to OSLog if enabled
            if forwardToOSLog {
                os_log("%@", log: osLog, type: level.osLogType, message)
            }
            
        } catch {
            // Fallback logging if JSON encoding fails
            let fallbackMessage = "JSON encoding failed: \(error.localizedDescription) - Original: \(message)"
            if forwardToOSLog {
                os_log("%@", log: osLog, type: .error, fallbackMessage)
            }
        }
    }
    
    /// Write JSON data to current log file
    /// Why file output: Enables log collection and upload for analysis
    private func writeToLogFile(_ jsonData: Data) {
        guard let logFileURL = currentLogFileURL else { return }
        
        do {
            // Append newline for NDJSON format
            var dataWithNewline = jsonData
            dataWithNewline.append(0x0a) // newline character
            
            // Append to log file
            if FileManager.default.fileExists(atPath: logFileURL.path) {
                let fileHandle = try FileHandle(forWritingTo: logFileURL)
                fileHandle.seekToEndOfFile()
                fileHandle.write(dataWithNewline)
                fileHandle.closeFile()
            } else {
                try dataWithNewline.write(to: logFileURL)
            }
            
            // Check if log rotation is needed
            checkLogRotation()
            
        } catch {
            // Silent failure for log writing to avoid recursive logging
            if forwardToOSLog {
                os_log("Failed to write log file: %@", log: osLog, type: .error, error.localizedDescription)
            }
        }
    }
    
    /// Setup log file for current session
    /// Why session-based files: Easier to correlate logs with app sessions
    private func setupLogFile() {
        guard let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            return
        }
        
        let logsDirectory = documentsDirectory.appendingPathComponent("Logs")
        
        // Create logs directory if needed
        try? FileManager.default.createDirectory(at: logsDirectory, withIntermediateDirectories: true)
        
        // Create log file with timestamp
        let timestamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let logFileName = "app-\(timestamp).log"
        currentLogFileURL = logsDirectory.appendingPathComponent(logFileName)
    }
    
    /// Setup global metadata that applies to all logs
    /// Why global metadata: Reduces repetition and ensures consistency
    private func setupGlobalMetadata() {
        globalMetadata = [
            "environment": AnyCodable(isDebugBuild() ? "development" : "production"),
            "locale": AnyCodable(Locale.current.identifier),
            "timezone": AnyCodable(TimeZone.current.identifier)
        ]
    }
    
    /// Check if current log file needs rotation
    /// Why rotation: Prevents log files from becoming too large
    private func checkLogRotation() {
        guard let logFileURL = currentLogFileURL else { return }
        
        do {
            let attributes = try FileManager.default.attributesOfItem(atPath: logFileURL.path)
            if let fileSize = attributes[.size] as? Int64, fileSize > 5_000_000 { // 5MB
                rotateLogFile()
            }
        } catch {
            // Ignore errors in size checking
        }
    }
    
    /// Rotate to a new log file
    /// Why rotation: Keeps individual files manageable for upload and analysis
    private func rotateLogFile() {
        setupLogFile()
        
        // Clean up old log files (keep last 7 days)
        cleanupOldLogFiles()
    }
    
    /// Clean up old log files to prevent disk usage growth
    /// Why cleanup: Mobile devices have limited storage
    private func cleanupOldLogFiles() {
        guard let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            return
        }
        
        let logsDirectory = documentsDirectory.appendingPathComponent("Logs")
        
        do {
            let logFiles = try FileManager.default.contentsOfDirectory(at: logsDirectory, includingPropertiesForKeys: [.creationDateKey])
            let cutoffDate = Date().addingTimeInterval(-7 * 24 * 60 * 60) // 7 days ago
            
            for logFile in logFiles {
                if let creationDate = try logFile.resourceValues(forKeys: [.creationDateKey]).creationDate,
                   creationDate < cutoffDate {
                    try FileManager.default.removeItem(at: logFile)
                }
            }
        } catch {
            // Ignore cleanup errors
        }
    }
    
    /// Check if this is a debug build
    /// Why debug detection: Different logging behavior for development vs production
    private func isDebugBuild() -> Bool {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }
}

// MARK: - Configuration Methods

extension JSONLogHandler {
    /// Configure log level at runtime
    /// Why runtime config: Enables dynamic verbosity control
    func setLogLevel(_ level: LogLevel) {
        self.logLevel = level
    }
    
    /// Add global metadata that applies to all logs
    /// Why global metadata: Service info, environment, etc.
    func addGlobalMetadata(_ metadata: [String: AnyCodable]) {
        for (key, value) in metadata {
            globalMetadata[key] = value
        }
    }
    
    /// Configure PII scrubbing
    /// Why configurable: Development might need raw data for debugging
    func setPIIScrubbing(enabled: Bool) {
        self.enablePIIScrubbing = enabled
    }
    
    /// Configure OSLog forwarding
    /// Why configurable: Production might want to disable console output
    func setOSLogForwarding(enabled: Bool) {
        self.forwardToOSLog = enabled
    }
}