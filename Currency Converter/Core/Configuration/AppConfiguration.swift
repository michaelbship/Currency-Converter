import Foundation

// MARK: - Configuration Environment

/// Represents different deployment environments
/// Why enum: Type-safe environment selection prevents configuration mistakes
enum ConfigurationEnvironment: String, CaseIterable {
    case development = "dev"
    case staging = "staging"
    case production = "prod"
    
    /// Human-readable description
    var description: String {
        switch self {
        case .development: return "Development"
        case .staging: return "Staging"
        case .production: return "Production"
        }
    }
}

// MARK: - App Configuration

/// Centralized configuration management for the entire application
/// Why centralized: Single source of truth for all configuration prevents
/// scattered hardcoded values and makes environment switching seamless
final class AppConfiguration: ConfigurationProviderProtocol {
    
    // MARK: - Singleton
    
    /// Shared configuration instance
    /// Why singleton: Configuration should be consistent across the entire app
    /// and expensive to recreate (reading from files, environment variables, etc.)
    static let shared = AppConfiguration()
    
    // MARK: - Properties
    
    /// Current deployment environment
    /// Why computed: Allows runtime environment detection based on build configuration
    private var currentEnvironment: ConfigurationEnvironment {
        #if DEBUG
        return .development
        #elseif STAGING
        return .staging
        #else
        return .production
        #endif
    }
    
    /// Configuration dictionary loaded from plist or environment
    /// Why lazy: Only load configuration when first accessed to improve app startup time
    private lazy var configurationData: [String: Any] = {
        loadConfiguration()
    }()
    
    // MARK: - Private Init
    
    /// Private initializer to enforce singleton pattern
    private init() {}
    
    // MARK: - ConfigurationProviderProtocol Implementation
    
    func getExchangeRateURL(baseCurrency: String) -> URL? {
        // Why environment-specific URLs: Different environments may use different endpoints
        // (local development server, staging API, production API)
        let baseURL: String
        
        switch currentEnvironment {
        case .development:
            // Why allow override: Developers might want to test against local server
            baseURL = getConfigValue("DEV_EXCHANGE_RATE_BASE_URL") ?? "https://open.er-api.com/v6/latest"
        case .staging:
            baseURL = getConfigValue("STAGING_EXCHANGE_RATE_BASE_URL") ?? "https://staging-api.yourserver.com/v1/rates"
        case .production:
            // Why fallback to external: If internal server fails, fall back to external API
            baseURL = getConfigValue("PROD_EXCHANGE_RATE_BASE_URL") ?? "https://api.yourserver.com/v1/rates"
        }
        
        return URL(string: "\(baseURL)/\(baseCurrency)")
    }
    
    func getAPIKey() -> String? {
        // Why environment-specific keys: Different environments use different API keys
        // for security and usage tracking
        switch currentEnvironment {
        case .development:
            return getConfigValue("DEV_API_KEY")
        case .staging:
            return getConfigValue("STAGING_API_KEY")
        case .production:
            return getConfigValue("PROD_API_KEY")
        }
    }
    
    func getCacheExpiryDuration() -> TimeInterval {
        // Why configurable: Different environments might need different cache durations
        // (development: short cache for testing, production: longer cache for efficiency)
        let defaultDuration: TimeInterval = 86400 // 24 hours
        
        guard let durationString = getConfigValue("CACHE_EXPIRY_DURATION"),
              let duration = TimeInterval(durationString) else {
            return defaultDuration
        }
        
        return duration
    }
    
    func getNetworkTimeout() -> TimeInterval {
        // Why configurable: Different environments might need different timeouts
        // (development: longer timeout for debugging, production: shorter for UX)
        let defaultTimeout: TimeInterval = 30.0
        
        guard let timeoutString = getConfigValue("NETWORK_TIMEOUT"),
              let timeout = TimeInterval(timeoutString) else {
            return defaultTimeout
        }
        
        return timeout
    }
    
    func isFeatureEnabled(_ feature: String) -> Bool {
        // Why feature flags: Enables A/B testing, gradual rollouts, and emergency shutoffs
        // without app store updates
        guard let featureValue = getConfigValue("FEATURE_\(feature.uppercased())") else {
            return false
        }
        
        return Bool(featureValue) ?? false
    }
    
    // MARK: - Additional Configuration Methods
    
    /// Get maximum number of cached conversion history items
    /// Why configurable: Different user tiers might have different limits
    func getMaxHistoryItems() -> Int {
        guard let maxString = getConfigValue("MAX_HISTORY_ITEMS"),
              let max = Int(maxString) else {
            return 20 // Default
        }
        return max
    }
    
    /// Get analytics provider configuration
    /// Why separate: Analytics might be disabled in development or use different providers
    func getAnalyticsProvider() -> String? {
        return getConfigValue("ANALYTICS_PROVIDER")
    }
    
    /// Check if internal server should be used instead of external API
    /// Why configurable: Allows gradual migration from external API to internal server
    func shouldUseInternalServer() -> Bool {
        return isFeatureEnabled("USE_INTERNAL_SERVER")
    }
    
    /// Get internal server base URL
    func getInternalServerURL() -> String? {
        return getConfigValue("INTERNAL_SERVER_URL")
    }
    
    
    // MARK: - Private Methods
    
    /// Load configuration from multiple sources (plist, environment variables, etc.)
    /// Why multiple sources: Flexibility in deployment and local development overrides
    private func loadConfiguration() -> [String: Any] {
        var config: [String: Any] = [:]
        
        // 1. Load from Configuration.plist
        if let plistConfig = loadFromPlist() {
            config.merge(plistConfig) { _, new in new }
        }
        
        // 2. Load from environment variables (overrides plist)
        let envConfig = loadFromEnvironmentVariables()
        config.merge(envConfig) { _, new in new }
        
        // 3. Load from Info.plist (overrides everything)
        if let infoPlistConfig = loadFromInfoPlist() {
            config.merge(infoPlistConfig) { _, new in new }
        }
        
        return config
    }
    
    /// Load configuration from Configuration.plist file
    /// Why plist: Easy to modify without code changes, version controlled
    private func loadFromPlist() -> [String: Any]? {
        guard let path = Bundle.main.path(forResource: "Configuration", ofType: "plist"),
              let plist = NSDictionary(contentsOfFile: path) as? [String: Any] else {
            print("Warning: Configuration.plist not found or invalid")
            return nil
        }
        
        // Get environment-specific configuration
        let environmentKey = currentEnvironment.rawValue
        if let environmentConfig = plist[environmentKey] as? [String: Any] {
            var config = plist
            config.merge(environmentConfig) { _, new in new }
            return config
        }
        
        return plist
    }
    
    /// Load configuration from environment variables
    /// Why environment variables: Essential for CI/CD, Docker deployments, and secure API keys
    private func loadFromEnvironmentVariables() -> [String: Any] {
        var config: [String: Any] = [:]
        
        // List of configuration keys to check in environment
        let envKeys = [
            "DEV_EXCHANGE_RATE_BASE_URL",
            "STAGING_EXCHANGE_RATE_BASE_URL", 
            "PROD_EXCHANGE_RATE_BASE_URL",
            "DEV_API_KEY",
            "STAGING_API_KEY",
            "PROD_API_KEY",
            "CACHE_EXPIRY_DURATION",
            "NETWORK_TIMEOUT",
            "MAX_HISTORY_ITEMS",
            "ANALYTICS_PROVIDER",
            "INTERNAL_SERVER_URL",
            "FEATURE_USE_INTERNAL_SERVER",
            "FEATURE_ANALYTICS_ENABLED",
            "FEATURE_OFFLINE_MODE"
        ]
        
        for key in envKeys {
            if let value = ProcessInfo.processInfo.environment[key] {
                config[key] = value
            }
        }
        
        return config
    }
    
    /// Load configuration from Info.plist
    /// Why Info.plist: Build-time configuration that can be set by build scripts
    private func loadFromInfoPlist() -> [String: Any]? {
        return Bundle.main.infoDictionary
    }
    
    /// Get configuration value with fallback chain
    /// Why fallback chain: Graceful degradation when configuration is missing
    private func getConfigValue(_ key: String) -> String? {
        // First check if we have the value in our loaded configuration
        if let value = configurationData[key] as? String {
            return value
        }
        
        // Fallback to direct environment variable check
        if let envValue = ProcessInfo.processInfo.environment[key] {
            return envValue
        }
        
        // Final fallback to Info.plist
        if let infoPlistValue = Bundle.main.infoDictionary?[key] as? String {
            return infoPlistValue
        }
        
        return nil
    }
}

// MARK: - Configuration Extensions

extension AppConfiguration {
    
    /// Get user-friendly display of current configuration (for debugging)
    /// Why debugging info: Helps developers understand which configuration is active
    var debugDescription: String {
        var description = "=== App Configuration ===\n"
        description += "Environment: \(currentEnvironment.description)\n"
        description += "Exchange Rate URL: \(getExchangeRateURL(baseCurrency: "USD")?.absoluteString ?? "Not configured")\n"
        description += "API Key: \(getAPIKey() != nil ? "Configured" : "Not configured")\n"
        description += "Cache Duration: \(getCacheExpiryDuration()) seconds\n"
        description += "Network Timeout: \(getNetworkTimeout()) seconds\n"
        description += "Use Internal Server: \(shouldUseInternalServer())\n"
        description += "Analytics Provider: \(getAnalyticsProvider() ?? "None")\n"
        return description
    }
    
    /// Validate that all required configuration is present
    /// Why validation: Prevents runtime failures due to missing configuration
    func validateConfiguration() -> [String] {
        var missingKeys: [String] = []
        
        // Check required configuration based on environment
        if getExchangeRateURL(baseCurrency: "USD") == nil {
            missingKeys.append("Exchange Rate URL")
        }
        
        if currentEnvironment == .production && getAPIKey() == nil {
            missingKeys.append("API Key (required in production)")
        }
        
        return missingKeys
    }
}