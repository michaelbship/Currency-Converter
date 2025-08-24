import Foundation
import Combine

// MARK: - Core Data Types

/// Core exchange rate data structure
/// Why here: Needed by protocols, so defined in core to avoid circular imports
struct ExchangeRateData: Equatable {
    let base: String
    let date: String
    let rates: [String: Double]
    let timestamp: Date
}

/// Currency information structure
/// Why here: Needed by protocols and used throughout the app
struct CurrencyInfo: Equatable {
    let code: String
    let name: String
    let symbol: String
    let emoji: String
}

// MARK: - Exchange Rate Provider Protocol

/// Protocol abstraction for exchange rate data providers
/// Why this exists: Enables dependency injection and easy testing by abstracting away
/// the concrete implementation of how exchange rates are fetched. Allows swapping
/// between external APIs, internal servers, or mock implementations for testing.
protocol ExchangeRateProviderProtocol {
    /// Publisher that emits exchange rate data changes
    /// Why Publisher: Reactive pattern allows multiple subscribers and automatic UI updates
    var exchangeRateDataPublisher: AnyPublisher<ExchangeRateData?, Never> { get }
    
    /// Publisher that emits loading state changes
    var isLoadingPublisher: AnyPublisher<Bool, Never> { get }
    
    /// Publisher that emits error messages
    var errorPublisher: AnyPublisher<String?, Never> { get }
    
    /// Publisher that emits offline status changes
    var isOfflinePublisher: AnyPublisher<Bool, Never> { get }
    
    /// Publisher that emits slow data status (free tier, non-realtime)
    var isUsingSlowDataPublisher: AnyPublisher<Bool, Never> { get }
    
    /// Fetch exchange rates for a specific base currency
    /// - Parameters:
    ///   - baseCurrency: The base currency code (e.g., "USD", "EUR")
    ///   - forceRefresh: Whether to bypass cache and fetch fresh data
    /// Why async: Non-blocking network operations prevent UI freezing
    func fetchExchangeRates(baseCurrency: String, forceRefresh: Bool) async throws -> ExchangeRateData
    
    /// Get currently cached exchange rate data
    /// Why separate method: Allows immediate access to cached data without triggering network calls
    func getCurrentData() -> ExchangeRateData?
}

// MARK: - Cache Provider Protocol

/// Protocol for cache storage implementations
/// Why separate: Enables testing with different cache implementations (memory, disk, mock)
/// and allows switching between UserDefaults, Core Data, or custom cache solutions
protocol CacheProviderProtocol {
    /// Store exchange rate data in cache
    /// - Parameter data: The exchange rate data to cache
    /// Why throws: Cache operations can fail (disk full, permissions, etc.)
    func store(_ data: ExchangeRateData) throws
    
    /// Retrieve cached exchange rate data
    /// - Returns: Cached data if available and valid, nil otherwise
    func retrieve() -> ExchangeRateData?
    
    /// Check if cached data has expired
    /// - Returns: True if cache is expired or missing
    func isExpired() -> Bool
    
    /// Clear all cached data
    /// Why needed: For logout, reset functionality, or cache corruption recovery
    func clear() throws
}

// MARK: - Network Provider Protocol

/// Protocol for network request implementations
/// Why abstracted: Enables testing with mock network responses and allows
/// switching between URLSession, Alamofire, or custom networking solutions
protocol NetworkProviderProtocol {
    /// Perform a network request and return data
    /// - Parameter request: The URL request to execute
    /// - Returns: Response data
    /// Why async throws: Network operations are asynchronous and can fail
    func performRequest(_ request: URLRequest) async throws -> Data
    
    /// Check current network connectivity status
    /// - Returns: True if network is available
    /// Why separate: Allows immediate connectivity checks without network calls
    func isNetworkAvailable() -> Bool
    
    /// Publisher for network connectivity changes
    /// Why Publisher: Reactive updates when network status changes
    var networkStatusPublisher: AnyPublisher<Bool, Never> { get }
}

// MARK: - Configuration Provider Protocol

/// Protocol for application configuration management
/// Why needed: Centralizes all configuration (API keys, endpoints, feature flags)
/// and enables environment-specific configurations (dev, staging, prod)
protocol ConfigurationProviderProtocol {
    /// Get API endpoint URL for exchange rates
    /// - Parameter baseCurrency: Base currency for the API call
    /// - Returns: Complete URL for the API request
    func getExchangeRateURL(baseCurrency: String) -> URL?
    
    /// Get API key if required
    /// - Returns: API key string if configured
    func getAPIKey() -> String?
    
    /// Get cache expiry duration in seconds
    /// - Returns: How long cached data should be considered valid
    func getCacheExpiryDuration() -> TimeInterval
    
    /// Get network request timeout duration
    /// - Returns: Maximum time to wait for network requests
    func getNetworkTimeout() -> TimeInterval
    
    /// Check if feature is enabled
    /// - Parameter feature: Feature identifier
    /// - Returns: True if feature should be enabled
    /// Why feature flags: Allows A/B testing and gradual feature rollouts
    func isFeatureEnabled(_ feature: String) -> Bool
    
    /// Check if internal server should be used instead of external API
    /// - Returns: True if internal server should be used
    /// Why method: Centralizes the logic for API provider selection
    func shouldUseInternalServer() -> Bool
    
    /// Get analytics provider configuration
    /// - Returns: Analytics provider name if configured
    /// Why method: Enables switching between analytics providers
    func getAnalyticsProvider() -> String?
    
    /// Validate that all required configuration is present
    /// - Returns: Array of missing configuration keys
    /// Why validation: Prevents runtime failures due to missing configuration
    func validateConfiguration() -> [String]
}

// MARK: - Currency Conversion Protocol

/// Protocol for currency conversion business logic
/// Why separate: Pure business logic can be tested independently of data sources
/// and UI components. Makes conversion algorithms swappable.
protocol CurrencyConversionProtocol {
    /// Convert amount between currencies using provided rates
    /// - Parameters:
    ///   - amount: Amount to convert
    ///   - fromCurrency: Source currency code
    ///   - toCurrency: Target currency code
    ///   - rates: Exchange rate data
    /// - Returns: Converted amount or nil if conversion fails
    func convert(
        amount: Decimal,
        from fromCurrency: String,
        to toCurrency: String,
        using rates: [String: Double]
    ) -> Decimal?
    
    /// Format currency amount for display
    /// - Parameters:
    ///   - amount: Amount to format
    ///   - currency: Currency code for formatting rules
    /// - Returns: Formatted currency string
    func formatCurrency(_ amount: Decimal, currency: String) -> String
    
    /// Get currency information (symbol, decimal places, etc.)
    /// - Parameter currencyCode: Currency code to get info for
    /// - Returns: Currency information object
    func getCurrencyInfo(for currencyCode: String) -> CurrencyInfo
}

// MARK: - Analytics Protocol

/// Protocol for analytics and tracking
/// Why separate: Enables testing without actual analytics calls and allows
/// switching between analytics providers (Firebase, Mixpanel, etc.)
protocol AnalyticsProviderProtocol {
    /// Track currency conversion event
    /// - Parameters:
    ///   - fromCurrency: Source currency
    ///   - toCurrency: Target currency
    ///   - amount: Converted amount
    func trackConversion(from fromCurrency: String, to toCurrency: String, amount: Decimal)
    
    /// Track API usage event
    /// - Parameters:
    ///   - provider: Which API provider was used
    ///   - cached: Whether data came from cache
    func trackAPIUsage(provider: String, cached: Bool)
    
    /// Track error event
    /// - Parameters:
    ///   - error: Error that occurred
    ///   - context: Where the error occurred
    func trackError(_ error: Error, context: String)
}