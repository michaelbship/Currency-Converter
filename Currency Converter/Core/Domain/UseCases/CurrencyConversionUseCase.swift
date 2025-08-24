import Foundation
import Combine

// MARK: - Currency Conversion Use Case

/// Use case that encapsulates all currency conversion business logic
/// Why use case pattern: Separates business logic from data access and UI concerns,
/// making the core functionality easily testable and reusable across different interfaces
final class CurrencyConversionUseCase: ObservableObject {
    
    // MARK: - Dependencies
    
    /// Exchange rate data provider (can be external API, internal server, or mock)
    /// Why protocol: Enables dependency injection and easy testing with mock providers
    private let exchangeRateProvider: ExchangeRateProviderProtocol
    
    /// Currency conversion business logic
    /// Why separate: Pure conversion logic can be tested independently
    private let currencyConverter: CurrencyConversionProtocol
    
    /// Analytics tracking for business insights
    /// Why optional: Analytics might be disabled in certain environments
    private let analyticsProvider: AnalyticsProviderProtocol?
    
    /// Application configuration
    private let configuration: ConfigurationProviderProtocol
    
    // MARK: - Published Properties
    
    /// Current exchange rate data
    /// Why Published: Enables reactive UI updates when data changes
    @Published var currentExchangeData: ExchangeRateData?
    
    /// Loading state for UI feedback
    @Published var isLoading: Bool = false
    
    /// Error messages for user feedback
    @Published var errorMessage: String?
    
    /// Offline status for UI indicators
    @Published var isOffline: Bool = false
    
    // MARK: - Private Properties
    
    /// Combine cancellables for memory management
    private var cancellables = Set<AnyCancellable>()
    
    // MARK: - Initialization
    
    /// Initialize use case with dependencies
    /// Why dependency injection: Makes testing easier and allows runtime configuration
    init(
        exchangeRateProvider: ExchangeRateProviderProtocol,
        currencyConverter: CurrencyConversionProtocol,
        analyticsProvider: AnalyticsProviderProtocol? = nil,
        configuration: ConfigurationProviderProtocol = AppConfiguration.shared
    ) {
        self.exchangeRateProvider = exchangeRateProvider
        self.currencyConverter = currencyConverter
        self.analyticsProvider = analyticsProvider
        self.configuration = configuration
        
        setupBindings()
    }
    
    // MARK: - Public Methods
    
    /// Fetch exchange rates for a specific base currency
    /// - Parameters:
    ///   - baseCurrency: Base currency code (e.g., "USD")
    ///   - forceRefresh: Whether to bypass cache
    /// Why async: Non-blocking operation prevents UI freezing
    func fetchExchangeRates(baseCurrency: String, forceRefresh: Bool = false) async {
        let startTime = CFAbsoluteTimeGetCurrent()
        
        AppLogger.shared.logAPICall("exchange-rates", method: "GET", metadata: [
            "base_currency": AnyCodable(baseCurrency),
            "force_refresh": AnyCodable(forceRefresh),
            "provider": AnyCodable(configuration.shouldUseInternalServer() ? "internal" : "external")
        ])
        
        do {
            let data = try await exchangeRateProvider.fetchExchangeRates(
                baseCurrency: baseCurrency,
                forceRefresh: forceRefresh
            )
            
            let duration = CFAbsoluteTimeGetCurrent() - startTime
            
            await MainActor.run {
                self.currentExchangeData = data
                self.errorMessage = nil
            }
            
            // Log successful fetch
            AppLogger.shared.logAPICall("exchange-rates", method: "GET", duration: duration, statusCode: 200, metadata: [
                "base_currency": AnyCodable(baseCurrency),
                "rates_count": AnyCodable(data.rates.count),
                "cached": AnyCodable(!forceRefresh)
            ])
            
            // Track API usage for analytics
            analyticsProvider?.trackAPIUsage(
                provider: configuration.shouldUseInternalServer() ? "internal" : "external",
                cached: !forceRefresh
            )
            
        } catch {
            let duration = CFAbsoluteTimeGetCurrent() - startTime
            
            await MainActor.run {
                self.errorMessage = error.localizedDescription
            }
            
            // Log failed fetch
            AppLogger.shared.logAPICall("exchange-rates", method: "GET", duration: duration, statusCode: 500, metadata: [
                "base_currency": AnyCodable(baseCurrency),
                "error": AnyCodable(error.localizedDescription)
            ])
            
            AppLogger.shared.logError(error, context: "Exchange rate fetch failed", metadata: [
                "base_currency": AnyCodable(baseCurrency),
                "force_refresh": AnyCodable(forceRefresh)
            ])
            
            analyticsProvider?.trackError(error, context: "fetchExchangeRates")
        }
    }
    
    /// Convert currency amount using current exchange rates
    /// - Parameters:
    ///   - amount: Amount to convert
    ///   - fromCurrency: Source currency code
    ///   - toCurrency: Target currency code
    /// - Returns: Conversion result with converted amount or error
    /// Why Result type: Clear success/failure handling without throwing
    func convertCurrency(
        amount: Decimal,
        from fromCurrency: String,
        to toCurrency: String
    ) -> ConversionResult {
        let startTime = CFAbsoluteTimeGetCurrent()
        
        // Validate inputs
        guard amount > 0 else {
            AppLogger.shared.warning("Invalid conversion amount", metadata: [
                "amount": AnyCodable(amount.description),
                "from": AnyCodable(fromCurrency),
                "to": AnyCodable(toCurrency)
            ], event: "conversion_invalid_amount")
            return .failure(.invalidAmount)
        }
        
        guard fromCurrency != toCurrency else {
            let duration = CFAbsoluteTimeGetCurrent() - startTime
            AppLogger.shared.logCurrencyConversion(
                from: fromCurrency,
                to: toCurrency,
                amount: amount,
                result: amount,
                duration: duration,
                metadata: ["conversion_type": AnyCodable("same_currency")]
            )
            
            return .success(ConversionData(
                originalAmount: amount,
                convertedAmount: amount,
                fromCurrency: fromCurrency,
                toCurrency: toCurrency,
                exchangeRate: 1.0,
                timestamp: Date()
            ))
        }
        
        // Check if we have exchange rate data
        guard let exchangeData = currentExchangeData else {
            AppLogger.shared.warning("No exchange rate data available for conversion", metadata: [
                "from": AnyCodable(fromCurrency),
                "to": AnyCodable(toCurrency),
                "amount": AnyCodable(amount.description)
            ], event: "conversion_no_data")
            return .failure(.noExchangeRateData)
        }
        
        // Perform conversion
        guard let convertedAmount = currencyConverter.convert(
            amount: amount,
            from: fromCurrency,
            to: toCurrency,
            using: exchangeData.rates
        ) else {
            let duration = CFAbsoluteTimeGetCurrent() - startTime
            AppLogger.shared.logCurrencyConversion(
                from: fromCurrency,
                to: toCurrency,
                amount: amount,
                result: nil,
                duration: duration,
                metadata: ["error": AnyCodable("conversion_failed")]
            )
            return .failure(.conversionFailed)
        }
        
        // Calculate exchange rate for display
        let exchangeRate = calculateExchangeRate(
            from: fromCurrency,
            to: toCurrency,
            using: exchangeData.rates
        )
        
        let conversionData = ConversionData(
            originalAmount: amount,
            convertedAmount: convertedAmount,
            fromCurrency: fromCurrency,
            toCurrency: toCurrency,
            exchangeRate: exchangeRate,
            timestamp: exchangeData.timestamp
        )
        
        let duration = CFAbsoluteTimeGetCurrent() - startTime
        
        // Log successful conversion
        AppLogger.shared.logCurrencyConversion(
            from: fromCurrency,
            to: toCurrency,
            amount: amount,
            result: convertedAmount,
            duration: duration,
            metadata: [
                "exchange_rate": AnyCodable(exchangeRate),
                "data_age_seconds": AnyCodable(Date().timeIntervalSince(exchangeData.timestamp))
            ]
        )
        
        // Track conversion for analytics
        analyticsProvider?.trackConversion(
            from: fromCurrency,
            to: toCurrency,
            amount: convertedAmount
        )
        
        return .success(conversionData)
    }
    
    /// Get available currency codes from current exchange data
    /// - Returns: Sorted array of currency codes
    /// Why computed: Always returns fresh data based on current exchange rates
    func getAvailableCurrencies() -> [String] {
        // ONLY return currencies from our curated supportedCurrencies list
        // Never merge with API data - the app should control what currencies are shown
        let supportedCurrencies = CurrencyInfo.supportedCurrencies.map { $0.code }
        return supportedCurrencies.sorted()
    }
    
    /// Format currency amount for display
    /// - Parameters:
    ///   - amount: Amount to format
    ///   - currency: Currency code
    /// - Returns: Formatted currency string
    func formatCurrency(_ amount: Decimal, currency: String) -> String {
        return currencyConverter.formatCurrency(amount, currency: currency)
    }
    
    /// Get currency information for display
    /// - Parameter currencyCode: Currency code
    /// - Returns: Currency information (symbol, name, etc.)
    func getCurrencyInfo(for currencyCode: String) -> CurrencyInfo {
        return currencyConverter.getCurrencyInfo(for: currencyCode)
    }
    
    /// Check if current exchange rate data is stale
    /// - Returns: True if data is older than configured cache duration
    /// Why separate method: UI can show appropriate indicators for stale data
    func isDataStale() -> Bool {
        guard let timestamp = currentExchangeData?.timestamp else {
            return true
        }
        
        let cacheExpiry = configuration.getCacheExpiryDuration()
        return Date().timeIntervalSince(timestamp) > cacheExpiry
    }
    
    // MARK: - Private Methods
    
    /// Setup reactive bindings to exchange rate provider
    /// Why reactive: Automatic UI updates when underlying data changes
    private func setupBindings() {
        // Bind exchange rate data
        exchangeRateProvider.exchangeRateDataPublisher
            .receive(on: DispatchQueue.main)
            .assign(to: \.currentExchangeData, on: self)
            .store(in: &cancellables)
        
        // Bind loading state
        exchangeRateProvider.isLoadingPublisher
            .receive(on: DispatchQueue.main)
            .assign(to: \.isLoading, on: self)
            .store(in: &cancellables)
        
        // Bind error messages
        exchangeRateProvider.errorPublisher
            .receive(on: DispatchQueue.main)
            .assign(to: \.errorMessage, on: self)
            .store(in: &cancellables)
        
        // Bind offline status
        exchangeRateProvider.isOfflinePublisher
            .receive(on: DispatchQueue.main)
            .assign(to: \.isOffline, on: self)
            .store(in: &cancellables)
    }
    
    /// Calculate exchange rate between two currencies
    /// - Parameters:
    ///   - fromCurrency: Source currency
    ///   - toCurrency: Target currency
    ///   - rates: Exchange rate data
    /// - Returns: Exchange rate for display purposes
    /// Why separate: Encapsulates the two-step conversion logic for rate calculation
    private func calculateExchangeRate(
        from fromCurrency: String,
        to toCurrency: String,
        using rates: [String: Double]
    ) -> Double {
        guard let fromRate = rates[fromCurrency],
              let toRate = rates[toCurrency],
              fromRate > 0 else {
            return 0.0
        }
        
        return toRate / fromRate
    }
}

// MARK: - Supporting Types

/// Result type for currency conversion operations
/// Why Result type: Clear success/failure semantics without exceptions
enum ConversionResult {
    case success(ConversionData)
    case failure(ConversionError)
}

/// Data structure representing a successful currency conversion
/// Why separate type: Encapsulates all conversion-related data for easy passing
struct ConversionData {
    let originalAmount: Decimal
    let convertedAmount: Decimal
    let fromCurrency: String
    let toCurrency: String
    let exchangeRate: Double
    let timestamp: Date
}

/// Specific errors that can occur during currency conversion
/// Why specific errors: Enables appropriate user messaging and error handling
enum ConversionError: LocalizedError, Equatable {
    case invalidAmount
    case noExchangeRateData
    case conversionFailed
    case unsupportedCurrency(String)
    
    var errorDescription: String? {
        switch self {
        case .invalidAmount:
            return "Please enter a valid amount greater than zero"
        case .noExchangeRateData:
            return "Exchange rate data not available. Please check your connection and try again."
        case .conversionFailed:
            return "Unable to convert between the selected currencies"
        case .unsupportedCurrency(let currency):
            return "Currency \(currency) is not supported"
        }
    }
}