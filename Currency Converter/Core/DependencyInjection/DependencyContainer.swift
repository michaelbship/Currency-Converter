import Foundation
import Combine

// MARK: - Dependency Container

/// Central dependency injection container for the application
/// Why dependency injection: Enables loose coupling, easy testing, and runtime configuration
/// Why container pattern: Centralizes dependency creation and management
final class DependencyContainer {
    
    // MARK: - Singleton
    
    /// Shared container instance
    /// Why singleton: Ensures consistent dependencies throughout the app
    static let shared = DependencyContainer()
    
    // MARK: - Private Properties
    
    /// Registry of created instances to enable singleton behavior
    /// Why registry: Prevents creating multiple instances of expensive services
    private var instances: [ObjectIdentifier: Any] = [:]
    
    /// Queue for thread-safe access to the registry
    /// Why queue: Prevents race conditions when multiple threads access dependencies
    private let registryQueue = DispatchQueue(label: "DependencyRegistry", attributes: .concurrent)
    
    // MARK: - Configuration
    
    /// Environment configuration (can be overridden for testing)
    /// Why configurable: Enables different configurations for testing vs production
    private var configurationOverride: ConfigurationProviderProtocol?
    
    /// Test mode flag to use mock providers instead of real ones
    /// Why flag: Prevents real network calls during testing that cause hanging
    private var isTestMode: Bool = false
    
    // MARK: - Initialization
    
    private init() {}
    
    /// Internal initializer for testing
    /// Why internal: Allows tests to create fresh containers without affecting shared state
    internal convenience init(testMode: Bool) {
        self.init()
        if testMode {
            self.isTestMode = true
        }
    }
    
    // MARK: - Public API
    
    /// Override configuration for testing
    /// Why override: Enables testing with mock configuration without changing production code
    func setConfiguration(_ configuration: ConfigurationProviderProtocol) {
        configurationOverride = configuration
    }
    
    /// Reset container (useful for testing)
    /// Why reset: Ensures clean state between tests
    func reset() {
        registryQueue.async(flags: .barrier) {
            self.instances.removeAll()
        }
        configurationOverride = nil
    }
    
    // MARK: - Service Resolution
    
    /// Get configuration provider
    /// Why method: Centralized access to configuration with override support
    func getConfiguration() -> ConfigurationProviderProtocol {
        return configurationOverride ?? AppConfiguration.shared
    }
    
    /// Get network provider
    /// Why factory: Network provider needs to be recreated in some scenarios
    func getNetworkProvider() -> NetworkProviderProtocol {
        return getSingleton(NetworkProviderProtocol.self) {
            if self.isTestMode {
                return MockNetworkProvider()
            } else {
                return NetworkProviderFactory.createNetworkProvider()
            }
        }
    }
    
    /// Get cache provider
    /// Why singleton: Cache should be consistent throughout the app
    func getCacheProvider() -> CacheProviderProtocol {
        return getSingleton(CacheProviderProtocol.self) {
            return CacheProviderFactory.createCacheProvider()
        }
    }
    
    /// Get currency conversion service
    /// Why singleton: Stateless service can be safely shared
    func getCurrencyConversionService() -> CurrencyConversionProtocol {
        return getSingleton(CurrencyConversionProtocol.self) {
            return CurrencyConversionService.shared
        }
    }
    
    /// Get analytics provider
    /// Why optional: Analytics might be disabled in certain configurations
    func getAnalyticsProvider() -> AnalyticsProviderProtocol? {
        guard getConfiguration().isFeatureEnabled("ANALYTICS_ENABLED") else {
            return nil
        }
        
        return getSingleton(AnalyticsProviderProtocol.self) {
            return AnalyticsProviderFactory.createAnalyticsProvider(configuration: self.getConfiguration())
        }
    }
    
    /// Get exchange rate repository
    /// Why factory method: Repository needs other dependencies injected
    func getExchangeRateRepository() -> ExchangeRateProviderProtocol {
        return getSingleton(ExchangeRateProviderProtocol.self) {
            return ExchangeRateRepository(
                networkProvider: self.getNetworkProvider(),
                cacheProvider: self.getCacheProvider(),
                configuration: self.getConfiguration(),
                analyticsProvider: self.getAnalyticsProvider()
            )
        }
    }
    
    /// Get currency conversion use case
    /// Why use case: Encapsulates business logic with proper dependencies
    func getCurrencyConversionUseCase() -> CurrencyConversionUseCase {
        return getSingleton(CurrencyConversionUseCase.self) {
            return CurrencyConversionUseCase(
                exchangeRateProvider: self.getExchangeRateRepository(),
                currencyConverter: self.getCurrencyConversionService(),
                analyticsProvider: self.getAnalyticsProvider(),
                configuration: self.getConfiguration()
            )
        }
    }
    
    // MARK: - Testing Support
    
    /// Register mock dependency for testing
    /// Why testing method: Enables injection of mock objects for unit tests
    func registerMock<T>(_ type: T.Type, instance: T) {
        let key = ObjectIdentifier(type)
        registryQueue.async(flags: .barrier) {
            self.instances[key] = instance
        }
    }
    
    /// Check if dependency is registered
    /// Why checking method: Useful for testing and debugging
    func isRegistered<T>(_ type: T.Type) -> Bool {
        let key = ObjectIdentifier(type)
        return registryQueue.sync {
            return instances[key] != nil
        }
    }
    
    // MARK: - Private Helper Methods
    
    /// Get or create singleton instance
    /// Why generic: Type-safe singleton management
    private func getSingleton<T>(_ type: T.Type, factory: () -> T) -> T {
        let key = ObjectIdentifier(type)
        
        return registryQueue.sync {
            if let instance = instances[key] as? T {
                return instance
            }
            
            // Create new instance without nested async to avoid deadlock
            let newInstance = factory()
            // Store it immediately in the same sync block
            instances[key] = newInstance
            return newInstance
        }
    }
}

// MARK: - Analytics Provider Factory

/// Factory for creating analytics providers
/// Why factory: Centralizes analytics provider creation and configuration
enum AnalyticsProviderFactory {
    
    /// Create analytics provider based on configuration
    /// Why factory method: Enables runtime selection of analytics provider
    static func createAnalyticsProvider(configuration: ConfigurationProviderProtocol? = nil) -> AnalyticsProviderProtocol {
        let config = configuration ?? AppConfiguration.shared
        
        guard let providerName = config.getAnalyticsProvider() else {
            return NoOpAnalyticsProvider()
        }
        
        switch providerName.lowercased() {
        case "firebase":
            return FirebaseAnalyticsProvider()
        case "mixpanel":
            return MixpanelAnalyticsProvider()
        case "console":
            return ConsoleAnalyticsProvider()
        default:
            return NoOpAnalyticsProvider()
        }
    }
}

// MARK: - Analytics Provider Implementations

/// No-op analytics provider for when analytics is disabled
/// Why no-op: Prevents crashes when analytics is disabled but code tries to track events
final class NoOpAnalyticsProvider: AnalyticsProviderProtocol {
    func trackConversion(from fromCurrency: String, to toCurrency: String, amount: Decimal) {
        // Do nothing
    }
    
    func trackAPIUsage(provider: String, cached: Bool) {
        // Do nothing
    }
    
    func trackError(_ error: Error, context: String) {
        // Do nothing
    }
}

/// Console analytics provider for debugging
/// Why console provider: Useful for development and debugging
final class ConsoleAnalyticsProvider: AnalyticsProviderProtocol {
    func trackConversion(from fromCurrency: String, to toCurrency: String, amount: Decimal) {
        print("📊 Analytics: Conversion \(fromCurrency) -> \(toCurrency), amount: \(amount)")
    }
    
    func trackAPIUsage(provider: String, cached: Bool) {
        print("📊 Analytics: API usage - provider: \(provider), cached: \(cached)")
    }
    
    func trackError(_ error: Error, context: String) {
        print("📊 Analytics: Error in \(context) - \(error.localizedDescription)")
    }
}

/// Firebase analytics provider (placeholder)
/// Why placeholder: Actual implementation would require Firebase SDK
final class FirebaseAnalyticsProvider: AnalyticsProviderProtocol {
    func trackConversion(from fromCurrency: String, to toCurrency: String, amount: Decimal) {
        // TODO: Implement Firebase Analytics tracking
        // FirebaseAnalytics.Analytics.logEvent("currency_conversion", parameters: [...])
    }
    
    func trackAPIUsage(provider: String, cached: Bool) {
        // TODO: Implement Firebase Analytics tracking
    }
    
    func trackError(_ error: Error, context: String) {
        // TODO: Implement Firebase Analytics tracking
    }
}

/// Mixpanel analytics provider (placeholder)
/// Why placeholder: Actual implementation would require Mixpanel SDK
final class MixpanelAnalyticsProvider: AnalyticsProviderProtocol {
    func trackConversion(from fromCurrency: String, to toCurrency: String, amount: Decimal) {
        // TODO: Implement Mixpanel tracking
        // Mixpanel.mainInstance().track(event: "Currency Conversion", properties: [...])
    }
    
    func trackAPIUsage(provider: String, cached: Bool) {
        // TODO: Implement Mixpanel tracking
    }
    
    func trackError(_ error: Error, context: String) {
        // TODO: Implement Mixpanel tracking
    }
}

// MARK: - Container Extensions for View Model Support

extension DependencyContainer {
    
    /// Create currency converter view model with dependencies
    /// Why factory method: Ensures view model gets all required dependencies
    func createCurrencyConverterViewModel() -> CurrencyConverterViewModel {
        return CurrencyConverterViewModel(
            conversionUseCase: getCurrencyConversionUseCase(),
            configuration: getConfiguration(),
            analyticsProvider: getAnalyticsProvider()
        )
    }
    
    /// Create starred pairs manager with dependencies
    /// Why factory method: Future starred pairs might need additional dependencies
    func createStarredPairsManager() -> StarredPairsManager {
        // For now, use existing singleton
        // In future, this could inject cache provider, analytics, etc.
        return StarredPairsManager.shared
    }
}

// MARK: - Dependency Validation

extension DependencyContainer {
    
    /// Validate that all required dependencies can be created
    /// Why validation: Helps catch configuration issues early
    func validateDependencies() -> [String] {
        var errors: [String] = []
        
        // Validate configuration
        let configErrors = getConfiguration().validateConfiguration()
        errors.append(contentsOf: configErrors)
        
        // Test that all services can be created
        _ = getNetworkProvider()
        _ = getCacheProvider()
        _ = getCurrencyConversionService()
        _ = getExchangeRateRepository()
        _ = getCurrencyConversionUseCase()
        
        return errors
    }
    
    /// Get debug information about registered dependencies
    /// Why debug info: Helps troubleshoot dependency injection issues
    var debugDescription: String {
        var description = "=== Dependency Container ===\n"
        description += "Registered instances: \(instances.count)\n"
        
        registryQueue.sync {
            for (_, value) in instances {
                let typeName = String(describing: type(of: value))
                description += "- \(typeName)\n"
            }
        }
        
        return description
    }
}