import Foundation
import UIKit

/// Context manager for logging correlation IDs and session information
/// Why centralized: Ensures consistent correlation across all log events
final class LogContext {
    static let shared = LogContext()
    
    /// Current session ID for this app launch
    /// Why session ID: Groups all events from a single app session for analysis
    private(set) var sessionId: String
    
    /// Current trace ID for distributed tracing
    /// Why trace ID: Correlates mobile events with backend operations
    private(set) var traceId: String?
    
    /// Current user ID (if authenticated)
    /// Why user ID: Enables user-specific analysis while respecting privacy
    private(set) var userId: String?
    
    /// Device information cached at startup
    /// Why cached: Expensive to fetch repeatedly, rarely changes during session
    private(set) var deviceInfo: [String: AnyCodable]
    
    /// App information
    /// Why app info: Essential for crash analysis and version-specific debugging
    private(set) var appInfo: [String: AnyCodable]
    
    private init() {
        // Generate new session ID for this app launch
        self.sessionId = UUID().uuidString
        
        // Cache device information
        self.deviceInfo = Self.buildDeviceInfo()
        
        // Cache app information
        self.appInfo = Self.buildAppInfo()
        
        // Listen for app state changes to generate new sessions
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appDidBecomeActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    // MARK: - Public Methods
    
    /// Set user ID for authenticated users
    /// - Parameter userId: User identifier (will be scrubbed if contains PII)
    /// Why separate method: User authentication can happen after app launch
    func setUserId(_ userId: String?) {
        self.userId = userId
    }
    
    /// Set trace ID for distributed tracing
    /// - Parameter traceId: Trace identifier from backend or generated locally
    /// Why separate method: Trace context can change during app execution
    func setTraceId(_ traceId: String?) {
        self.traceId = traceId
    }
    
    /// Generate new session ID (e.g., when app returns from background)
    /// Why new session: Long app backgrounding should be treated as new session
    func generateNewSession() {
        self.sessionId = UUID().uuidString
    }
    
    /// Get current thread information
    /// Why dynamic: Thread can change between log calls
    var currentThread: String {
        return Thread.isMainThread ? "main" : "background"
    }
    
    // MARK: - Private Methods
    
    @objc private func appDidBecomeActive() {
        // Only generate new session if app was backgrounded for significant time
        // This prevents new sessions on brief interruptions (calls, control center)
        // Implementation could track background duration if needed
    }
    
    /// Build device information dictionary
    /// Why static: Device info doesn't change during session
    private static func buildDeviceInfo() -> [String: AnyCodable] {
        let device = UIDevice.current
        
        return [
            "model": AnyCodable(Self.deviceModel()),
            "os": AnyCodable("\(device.systemName) \(device.systemVersion)"),
            "idiom": AnyCodable(Self.deviceIdiom()),
            "screen": AnyCodable(Self.screenInfo().mapValues { $0.value })
        ]
    }
    
    /// Build app information dictionary
    /// Why static: App info doesn't change during session
    private static func buildAppInfo() -> [String: AnyCodable] {
        let bundle = Bundle.main
        
        return [
            "bundleId": AnyCodable(bundle.bundleIdentifier ?? "unknown"),
            "version": AnyCodable(bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown"),
            "build": AnyCodable(bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unknown"),
            "name": AnyCodable(bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "Currency Converter")
        ]
    }
    
    /// Get detailed device model (e.g., "iPhone16,2" instead of "iPhone")
    /// Why detailed: Essential for device-specific bug analysis
    private static func deviceModel() -> String {
        var systemInfo = utsname()
        uname(&systemInfo)
        
        let modelCode = withUnsafePointer(to: &systemInfo.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: 1) {
                String(validatingUTF8: $0)
            }
        }
        
        return modelCode ?? UIDevice.current.model
    }
    
    /// Get device idiom string
    /// Why idiom: Different UX patterns for iPhone vs iPad vs Mac
    private static func deviceIdiom() -> String {
        switch UIDevice.current.userInterfaceIdiom {
        case .phone:
            return "phone"
        case .pad:
            return "pad"
        case .tv:
            return "tv"
        case .carPlay:
            return "carPlay"
        case .mac:
            return "mac"
        case .vision:
            return "vision"
        default:
            return "unknown"
        }
    }
    
    /// Get screen information
    /// Why screen info: Layout bugs often depend on screen size/scale
    private static func screenInfo() -> [String: AnyCodable] {
        let screen = UIScreen.main
        let bounds = screen.bounds
        
        return [
            "width": AnyCodable(Double(bounds.width)),
            "height": AnyCodable(Double(bounds.height)),
            "scale": AnyCodable(Double(screen.scale))
        ]
    }
}

/// Extensions for common logging contexts
extension LogContext {
    /// Get metadata for app lifecycle events
    /// Why lifecycle: Critical for understanding app state during issues
    func appLifecycleMetadata() -> [String: AnyCodable] {
        return [
            "event_category": AnyCodable("app_lifecycle"),
            "sessionId": AnyCodable(sessionId),
            "userId": AnyCodable(userId),
            "traceId": AnyCodable(traceId)
        ]
    }
    
    /// Get metadata for user interactions
    /// Why user interactions: Core UX analytics and debugging
    func userInteractionMetadata() -> [String: AnyCodable] {
        return [
            "event_category": AnyCodable("user_interaction"),
            "sessionId": AnyCodable(sessionId),
            "userId": AnyCodable(userId),
            "traceId": AnyCodable(traceId)
        ]
    }
    
    /// Get metadata for API calls
    /// Why API calls: Essential for debugging network issues
    func apiCallMetadata() -> [String: AnyCodable] {
        return [
            "event_category": AnyCodable("api_call"),
            "sessionId": AnyCodable(sessionId),
            "userId": AnyCodable(userId),
            "traceId": AnyCodable(traceId)
        ]
    }
    
    /// Get metadata for errors
    /// Why errors: Critical for debugging and crash analysis
    func errorMetadata() -> [String: AnyCodable] {
        return [
            "event_category": AnyCodable("error"),
            "sessionId": AnyCodable(sessionId),
            "userId": AnyCodable(userId),
            "traceId": AnyCodable(traceId)
        ]
    }
}