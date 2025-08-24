import Foundation
import OSLog

/// Logging levels following SwiftLog standard
/// Why seven levels: Provides granular control over log verbosity and filtering
public enum LogLevel: CaseIterable, Codable {
    case trace
    case debug
    case info
    case notice
    case warning
    case error
    case critical
    
    /// Convert to OSLog type for unified logging
    /// Why mapping: Enables forwarding to Apple's unified logging system
    var osLogType: OSLogType {
        switch self {
        case .trace, .debug:
            return .debug
        case .info, .notice:
            return .info
        case .warning:
            return .default
        case .error:
            return .error
        case .critical:
            return .fault
        }
    }
    
    /// Numeric value for level comparison
    /// Why numeric: Enables filtering (e.g., show only warning and above)
    var numericValue: Int {
        switch self {
        case .trace: return 0
        case .debug: return 1
        case .info: return 2
        case .notice: return 3
        case .warning: return 4
        case .error: return 5
        case .critical: return 6
        }
    }
    
    /// String representation for JSON output
    var stringValue: String {
        switch self {
        case .trace: return "trace"
        case .debug: return "debug"
        case .info: return "info"
        case .notice: return "notice"
        case .warning: return "warning"
        case .error: return "error"
        case .critical: return "critical"
        }
    }
}

extension LogLevel: Comparable {
    public static func < (lhs: LogLevel, rhs: LogLevel) -> Bool {
        return lhs.numericValue < rhs.numericValue
    }
}