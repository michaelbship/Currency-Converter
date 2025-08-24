import Foundation

/// Global logger instance for the Currency Converter app
/// Why global: Simplifies logging throughout the app while maintaining configuration control
final class AppLogger {
    
    // MARK: - Singleton
    
    /// Shared logger instance
    /// Why singleton: Ensures consistent logging configuration across the app
    static let shared = AppLogger()
    
    // MARK: - Private Properties
    
    /// Underlying JSON log handler
    private let jsonLogHandler: JSONLogHandler
    
    /// Whether verbose logging is enabled
    /// Why configurable: Allows users to enable detailed logging for support
    private var verboseLoggingEnabled: Bool = false
    
    // MARK: - Initialization
    
    private init() {
        self.jsonLogHandler = JSONLogHandler()
        
        // Configure based on build type
        #if DEBUG
        jsonLogHandler.setLogLevel(.debug)
        jsonLogHandler.setPIIScrubbing(enabled: false) // Raw data for development
        #else
        jsonLogHandler.setLogLevel(.info)
        jsonLogHandler.setPIIScrubbing(enabled: true)  // Privacy protection for production
        #endif
        
        // Load user preferences
        loadLoggingPreferences()
    }
    
    // MARK: - Public Logging Methods
    
    /// Log a trace message (most verbose)
    /// Why trace: Fine-grained debugging information
    func trace(_ message: String, metadata: [String: AnyCodable] = [:], event: String? = nil, file: String = #file, function: String = #function, line: UInt = #line) {
        jsonLogHandler.trace(message, metadata: metadata, event: event, file: file, function: function, line: line)
    }
    
    /// Log a debug message
    /// Why debug: Development and troubleshooting information
    func debug(_ message: String, metadata: [String: AnyCodable] = [:], event: String? = nil, file: String = #file, function: String = #function, line: UInt = #line) {
        jsonLogHandler.debug(message, metadata: metadata, event: event, file: file, function: function, line: line)
    }
    
    /// Log an info message
    /// Why info: General application flow and significant events
    func info(_ message: String, metadata: [String: AnyCodable] = [:], event: String? = nil, file: String = #file, function: String = #function, line: UInt = #line) {
        jsonLogHandler.info(message, metadata: metadata, event: event, file: file, function: function, line: line)
    }
    
    /// Log a notice message
    /// Why notice: Important but non-critical information
    func notice(_ message: String, metadata: [String: AnyCodable] = [:], event: String? = nil, file: String = #file, function: String = #function, line: UInt = #line) {
        jsonLogHandler.notice(message, metadata: metadata, event: event, file: file, function: function, line: line)
    }
    
    /// Log a warning message
    /// Why warning: Potentially problematic situations
    func warning(_ message: String, metadata: [String: AnyCodable] = [:], event: String? = nil, file: String = #file, function: String = #function, line: UInt = #line) {
        jsonLogHandler.warning(message, metadata: metadata, event: event, file: file, function: function, line: line)
    }
    
    /// Log an error message
    /// Why error: Error conditions that don't prevent continued operation
    func error(_ message: String, metadata: [String: AnyCodable] = [:], event: String? = nil, file: String = #file, function: String = #function, line: UInt = #line) {
        jsonLogHandler.error(message, metadata: metadata, event: event, file: file, function: function, line: line)
    }
    
    /// Log a critical message
    /// Why critical: Serious errors that may cause app failure
    func critical(_ message: String, metadata: [String: AnyCodable] = [:], event: String? = nil, file: String = #file, function: String = #function, line: UInt = #line) {
        jsonLogHandler.critical(message, metadata: metadata, event: event, file: file, function: function, line: line)
    }
    
    // MARK: - Convenience Methods for Common Events
    
    /// Log app lifecycle events
    /// Why specific method: Ensures consistent event naming and metadata
    func logAppLifecycle(_ event: String, metadata: [String: AnyCodable] = [:]) {
        let context = LogContext.shared
        var fullMetadata = context.appLifecycleMetadata()
        fullMetadata.merge(metadata) { _, new in new }
        
        info("App lifecycle event: \(event)", metadata: fullMetadata, event: "app_lifecycle_\(event)")
    }
    
    /// Log user interactions
    /// Why specific method: Critical for UX analysis and debugging
    func logUserInteraction(_ action: String, screen: String? = nil, metadata: [String: AnyCodable] = [:]) {
        let context = LogContext.shared
        var fullMetadata = context.userInteractionMetadata()
        
        if let screen = screen {
            fullMetadata["screen"] = AnyCodable(screen)
        }
        fullMetadata["action"] = AnyCodable(action)
        fullMetadata.merge(metadata) { _, new in new }
        
        info("User interaction: \(action)", metadata: fullMetadata, event: "user_interaction")
    }
    
    /// Log API calls
    /// Why specific method: Essential for network debugging and monitoring
    func logAPICall(_ endpoint: String, method: String = "GET", duration: TimeInterval? = nil, statusCode: Int? = nil, metadata: [String: AnyCodable] = [:]) {
        let context = LogContext.shared
        var fullMetadata = context.apiCallMetadata()
        
        fullMetadata["endpoint"] = AnyCodable(endpoint)
        fullMetadata["method"] = AnyCodable(method)
        
        if let duration = duration {
            fullMetadata["duration_ms"] = AnyCodable(Int(duration * 1000))
        }
        
        if let statusCode = statusCode {
            fullMetadata["status_code"] = AnyCodable(statusCode)
        }
        
        fullMetadata.merge(metadata) { _, new in new }
        
        let level: LogLevel = (statusCode ?? 200) >= 400 ? .error : .info
        let message = "API call \(method) \(endpoint)"
        
        jsonLogHandler.log(level: level, message: message, metadata: fullMetadata, event: "api_call")
    }
    
    /// Log currency conversion events
    /// Why specific method: Core app functionality requires detailed tracking
    func logCurrencyConversion(from: String, to: String, amount: Decimal, result: Decimal?, duration: TimeInterval? = nil, metadata: [String: AnyCodable] = [:]) {
        var fullMetadata: [String: AnyCodable] = [
            "from_currency": AnyCodable(from),
            "to_currency": AnyCodable(to),
            "amount": AnyCodable(amount.description),
            "conversion_pair": AnyCodable("\(from)_to_\(to)")
        ]
        
        if let result = result {
            fullMetadata["result"] = AnyCodable(result.description)
        }
        
        if let duration = duration {
            fullMetadata["duration_ms"] = AnyCodable(Int(duration * 1000))
        }
        
        fullMetadata.merge(metadata) { _, new in new }
        
        let message = result != nil ? "Currency conversion successful" : "Currency conversion failed"
        let level: LogLevel = result != nil ? .info : .error
        
        jsonLogHandler.log(level: level, message: message, metadata: fullMetadata, event: "currency_conversion")
    }
    
    /// Log error with automatic metadata enrichment
    /// Why enriched errors: Provides maximum context for debugging
    func logError(_ error: Error, context: String? = nil, metadata: [String: AnyCodable] = [:], file: String = #file, function: String = #function, line: UInt = #line) {
        let logContext = LogContext.shared
        var fullMetadata = logContext.errorMetadata()
        
        fullMetadata["error_type"] = AnyCodable(String(describing: type(of: error)))
        fullMetadata["error_code"] = AnyCodable((error as NSError).code)
        fullMetadata["error_domain"] = AnyCodable((error as NSError).domain)
        
        if let context = context {
            fullMetadata["error_context"] = AnyCodable(context)
        }
        
        fullMetadata.merge(metadata) { _, new in new }
        
        let message = context != nil ? "\(context!): \(error.localizedDescription)" : error.localizedDescription
        
        jsonLogHandler.error(message, metadata: fullMetadata, event: "error_occurred", file: file, function: function, line: line)
    }
    
    /// Log performance metrics
    /// Why performance: Essential for app optimization and user experience
    func logPerformance(_ operation: String, duration: TimeInterval, metadata: [String: AnyCodable] = [:]) {
        var fullMetadata: [String: AnyCodable] = [
            "operation": AnyCodable(operation),
            "duration_ms": AnyCodable(Int(duration * 1000))
        ]
        
        fullMetadata.merge(metadata) { _, new in new }
        
        let message = "Performance: \(operation) completed in \(String(format: "%.2f", duration * 1000))ms"
        let level: LogLevel = duration > 2.0 ? .warning : .info
        
        jsonLogHandler.log(level: level, message: message, metadata: fullMetadata, event: "performance_metric")
    }
    
    // MARK: - Configuration Methods
    
    /// Enable or disable verbose logging
    /// Why user control: Allows users to provide detailed logs for support
    func setVerboseLogging(enabled: Bool) {
        verboseLoggingEnabled = enabled
        
        if enabled {
            jsonLogHandler.setLogLevel(.trace)
        } else {
            #if DEBUG
            jsonLogHandler.setLogLevel(.debug)
            #else
            jsonLogHandler.setLogLevel(.info)
            #endif
        }
        
        UserDefaults.standard.set(enabled, forKey: "VerboseLoggingEnabled")
        info("Verbose logging \(enabled ? "enabled" : "disabled")", event: "logging_config_changed")
    }
    
    /// Set user ID for log correlation
    /// Why user correlation: Enables user-specific analysis while respecting privacy
    func setUserId(_ userId: String?) {
        LogContext.shared.setUserId(userId)
        info("User ID set for logging", metadata: ["has_user_id": AnyCodable(userId != nil)], event: "user_identified")
    }
    
    /// Set trace ID for distributed tracing
    /// Why trace correlation: Links mobile events with backend operations
    func setTraceId(_ traceId: String?) {
        LogContext.shared.setTraceId(traceId)
    }
    
    /// Configure log upload endpoint
    /// Why configurable: Different environments might use different endpoints
    func setLogUploadEndpoint(_ endpoint: String) {
        jsonLogHandler.addGlobalMetadata(["log_upload_endpoint": AnyCodable(endpoint)])
    }
    
    // MARK: - Private Methods
    
    /// Load logging preferences from UserDefaults
    /// Why persistent: User preferences should survive app restarts
    private func loadLoggingPreferences() {
        let verboseEnabled = UserDefaults.standard.bool(forKey: "VerboseLoggingEnabled")
        if verboseEnabled {
            setVerboseLogging(enabled: true)
        }
    }
}

// MARK: - Global Convenience Functions

/// Global logging functions for easy access throughout the app
/// Why global functions: Reduces boilerplate while maintaining structured logging

/// Log trace message globally
func logTrace(_ message: String, metadata: [String: AnyCodable] = [:], event: String? = nil, file: String = #file, function: String = #function, line: UInt = #line) {
    AppLogger.shared.trace(message, metadata: metadata, event: event, file: file, function: function, line: line)
}

/// Log debug message globally
func logDebug(_ message: String, metadata: [String: AnyCodable] = [:], event: String? = nil, file: String = #file, function: String = #function, line: UInt = #line) {
    AppLogger.shared.debug(message, metadata: metadata, event: event, file: file, function: function, line: line)
}

/// Log info message globally
func logInfo(_ message: String, metadata: [String: AnyCodable] = [:], event: String? = nil, file: String = #file, function: String = #function, line: UInt = #line) {
    AppLogger.shared.info(message, metadata: metadata, event: event, file: file, function: function, line: line)
}

/// Log warning message globally
func logWarning(_ message: String, metadata: [String: AnyCodable] = [:], event: String? = nil, file: String = #file, function: String = #function, line: UInt = #line) {
    AppLogger.shared.warning(message, metadata: metadata, event: event, file: file, function: function, line: line)
}

/// Log error message globally
func logError(_ message: String, metadata: [String: AnyCodable] = [:], event: String? = nil, file: String = #file, function: String = #function, line: UInt = #line) {
    AppLogger.shared.error(message, metadata: metadata, event: event, file: file, function: function, line: line)
}

/// Log error object globally
func logError(_ error: Error, context: String? = nil, metadata: [String: AnyCodable] = [:], file: String = #file, function: String = #function, line: UInt = #line) {
    AppLogger.shared.logError(error, context: context, metadata: metadata, file: file, function: function, line: line)
}

// MARK: - Performance Logging Helper

/// Helper for measuring and logging performance
/// Why helper: Ensures consistent performance measurement and logging
final class PerformanceLogger {
    private let operation: String
    private let startTime: CFAbsoluteTime
    private var metadata: [String: AnyCodable]
    
    init(operation: String, metadata: [String: AnyCodable] = [:]) {
        self.operation = operation
        self.startTime = CFAbsoluteTimeGetCurrent()
        self.metadata = metadata
    }
    
    func finish(additionalMetadata: [String: AnyCodable] = [:]) {
        let duration = CFAbsoluteTimeGetCurrent() - startTime
        metadata.merge(additionalMetadata) { _, new in new }
        
        AppLogger.shared.logPerformance(operation, duration: duration, metadata: metadata)
    }
    
    deinit {
        // Auto-finish if not explicitly finished
        let duration = CFAbsoluteTimeGetCurrent() - startTime
        AppLogger.shared.logPerformance(operation, duration: duration, metadata: metadata)
    }
}

/// Convenience function for performance measurement
/// Why convenience: Makes performance logging as easy as adding one line
func measurePerformance<T>(operation: String, metadata: [String: AnyCodable] = [:], _ block: () throws -> T) rethrows -> T {
    let logger = PerformanceLogger(operation: operation, metadata: metadata)
    let result = try block()
    logger.finish()
    return result
}