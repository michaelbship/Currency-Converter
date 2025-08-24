import Foundation
import Combine

// MARK: - Exchange Rate Repository

/// Repository that manages exchange rate data from multiple sources (cache, network, etc.)
/// Why repository pattern: Abstracts data source details from business logic,
/// enables easy testing with mock data sources, and provides a clean API for data access
final class ExchangeRateRepository: ExchangeRateProviderProtocol {
    
    // MARK: - Dependencies
    
    /// Network provider for fetching fresh data
    /// Why abstracted: Enables testing with mock network and switching between HTTP clients
    private let networkProvider: NetworkProviderProtocol
    
    /// Cache provider for storing and retrieving cached data
    /// Why abstracted: Enables testing with mock cache and switching between storage solutions
    private let cacheProvider: CacheProviderProtocol
    
    /// Configuration for URLs, timeouts, etc.
    private let configuration: ConfigurationProviderProtocol
    
    /// Analytics provider for tracking usage
    private let analyticsProvider: AnalyticsProviderProtocol?
    
    // MARK: - Published Properties
    
    /// Current exchange rate data
    /// Why @Published: Enables reactive UI updates
    @Published private var exchangeRateData: ExchangeRateData?
    
    /// Loading state
    @Published private var isLoading: Bool = false
    
    /// Error message
    @Published private var error: String?
    
    /// Offline status
    @Published private var isOffline: Bool = false
    @Published private var isUsingSlowData: Bool = true // Free tier = slow updates
    
    // MARK: - Protocol Publishers
    
    var exchangeRateDataPublisher: AnyPublisher<ExchangeRateData?, Never> {
        $exchangeRateData.eraseToAnyPublisher()
    }
    
    var isLoadingPublisher: AnyPublisher<Bool, Never> {
        $isLoading.eraseToAnyPublisher()
    }
    
    var errorPublisher: AnyPublisher<String?, Never> {
        $error.eraseToAnyPublisher()
    }
    
    var isOfflinePublisher: AnyPublisher<Bool, Never> {
        $isOffline.eraseToAnyPublisher()
    }
    
    var isUsingSlowDataPublisher: AnyPublisher<Bool, Never> {
        $isUsingSlowData.eraseToAnyPublisher()
    }
    
    // MARK: - Private Properties
    
    /// Combine cancellables for memory management
    private var cancellables = Set<AnyCancellable>()
    
    // MARK: - Initialization
    
    /// Initialize repository with dependencies
    /// Why dependency injection: Enables testing and runtime configuration
    init(
        networkProvider: NetworkProviderProtocol,
        cacheProvider: CacheProviderProtocol,
        configuration: ConfigurationProviderProtocol = AppConfiguration.shared,
        analyticsProvider: AnalyticsProviderProtocol? = nil
    ) {
        self.networkProvider = networkProvider
        self.cacheProvider = cacheProvider
        self.configuration = configuration
        self.analyticsProvider = analyticsProvider
        
        setupNetworkMonitoring()
        loadInitialData()
    }
    
    // MARK: - ExchangeRateProviderProtocol Implementation
    
    func fetchExchangeRates(baseCurrency: String, forceRefresh: Bool) async throws -> ExchangeRateData {
        return try await withCheckedThrowingContinuation { continuation in
            fetchExchangeRatesInternal(baseCurrency: baseCurrency, forceRefresh: forceRefresh) { result in
                continuation.resume(with: result)
            }
        }
    }
    
    func getCurrentData() -> ExchangeRateData? {
        return exchangeRateData
    }
    
    // MARK: - Private Methods
    
    /// Internal method for fetching exchange rates with callback
    /// Why internal method: Bridges async/await with callback-based implementation
    private func fetchExchangeRatesInternal(
        baseCurrency: String,
        forceRefresh: Bool,
        completion: @escaping (Result<ExchangeRateData, Error>) -> Void
    ) {
        // Check if we should use cached data
        if !forceRefresh, !isOffline, let cachedData = getCachedDataIfValid(baseCurrency: baseCurrency) {
            print("📦 Repository: Using cached data (not force refresh)")
            DispatchQueue.main.async {
                self.exchangeRateData = cachedData
                self.error = nil
                // Using valid cached data, not offline but still slow (free tier)
                self.isOffline = false
                self.isUsingSlowData = true
            }
            completion(.success(cachedData))
            analyticsProvider?.trackAPIUsage(provider: "cache", cached: true)
            return
        }
        
        print("🌐 Repository: Fetching fresh data (forceRefresh: \(forceRefresh))")
        
        // If offline, try to use any cached data (even if expired)
        if isOffline {
            if let cachedData = cacheProvider.retrieve() {
                DispatchQueue.main.async {
                    self.exchangeRateData = cachedData
                    self.error = "Using offline data"
                    // Truly offline - confirmed both offline and using fallback
                    self.isOffline = true
                    self.isUsingSlowData = false
                }
                completion(.success(cachedData))
                return
            } else {
                let offlineError = ExchangeRateError.noNetworkConnection
                DispatchQueue.main.async {
                    self.error = offlineError.localizedDescription
                }
                completion(.failure(offlineError))
                return
            }
        }
        
        // Fetch fresh data from network
        DispatchQueue.main.async {
            self.isLoading = true
            self.error = nil
        }
        
        Task {
            do {
                let data = try await fetchFromNetwork(baseCurrency: baseCurrency)
                
                print("✅ Repository: Successfully fetched data")
                print("📅 Repository: Timestamp: \(data.timestamp)")
                print("📅 Repository: Date: \(data.date)")
                print("💱 Repository: Base: \(data.base)")
                
                DispatchQueue.main.async { [weak self] in
                    guard let self = self else { return }
                    self.exchangeRateData = data
                    self.isLoading = false
                    self.error = nil
                    // Successfully fetched data - not offline, but using slow/free tier
                    self.isOffline = false
                    self.isUsingSlowData = true
                }
                
                // Cache the fresh data
                try? cacheProvider.store(data)
                print("💾 Repository: Stored data in cache")
                
                completion(.success(data))
                
                analyticsProvider?.trackAPIUsage(
                    provider: configuration.shouldUseInternalServer() ? "internal" : "external",
                    cached: false
                )
                
            } catch {
                // Handle network error - try cached data as fallback
                let cachedData = cacheProvider.retrieve()
                
                DispatchQueue.main.async { [weak self] in
                    guard let self = self else { return }
                    self.isLoading = false
                    
                    if let fallbackData = cachedData {
                        self.exchangeRateData = fallbackData
                        self.error = "Using cached data. \(error.localizedDescription)"
                        // Network failed, using cached data - this is truly offline
                        self.isOffline = true
                        self.isUsingSlowData = false
                    } else {
                        self.error = error.localizedDescription
                        // Network failed, no cached data - also offline
                        self.isOffline = true
                        self.isUsingSlowData = false
                    }
                }
                
                if let fallbackData = cachedData {
                    completion(.success(fallbackData))
                } else {
                    completion(.failure(error))
                }
                
                analyticsProvider?.trackError(error, context: "fetchExchangeRates")
            }
        }
    }
    
    /// Fetch exchange rate data from network
    /// Why separate method: Isolates network logic for easier testing and error handling
    private func fetchFromNetwork(baseCurrency: String) async throws -> ExchangeRateData {
        guard let url = configuration.getExchangeRateURL(baseCurrency: baseCurrency) else {
            throw ExchangeRateError.invalidConfiguration
        }
        
        var request = URLRequest(url: url)
        request.timeoutInterval = configuration.getNetworkTimeout()
        
        // Add API key if required
        if let apiKey = configuration.getAPIKey() {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }
        
        // Add headers for rate limiting and analytics
        request.setValue("Currency-Converter-iOS/1.0", forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        
        let data = try await networkProvider.performRequest(request)
        
        // Parse response based on API format
        if configuration.shouldUseInternalServer() {
            return try parseInternalServerResponse(data)
        } else {
            return try parseExternalAPIResponse(data)
        }
    }
    
    /// Parse response from external API (e.g., open.er-api.com)
    /// Why separate parsing: Different APIs have different response formats
    private func parseExternalAPIResponse(_ data: Data) throws -> ExchangeRateData {
        let decoder = JSONDecoder()
        let response = try decoder.decode(ExchangeRateResponse.self, from: data)
        
        return ExchangeRateData(
            base: response.baseCode,
            date: response.timeLastUpdateUTC ?? "",
            rates: response.rates,
            timestamp: Date(timeIntervalSince1970: response.timeLastUpdateUnix)
        )
    }
    
    /// Parse response from internal server
    /// Why separate parsing: Internal server might use different response format
    private func parseInternalServerResponse(_ data: Data) throws -> ExchangeRateData {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        
        // Assuming internal server uses a cleaner format
        let response = try decoder.decode(InternalServerResponse.self, from: data)
        
        return ExchangeRateData(
            base: response.baseCurrency,
            date: ISO8601DateFormatter().string(from: response.lastUpdated),
            rates: response.exchangeRates,
            timestamp: response.lastUpdated
        )
    }
    
    /// Get cached data if it's valid for the requested base currency
    /// Why validation: Ensures cached data matches request and hasn't expired
    private func getCachedDataIfValid(baseCurrency: String) -> ExchangeRateData? {
        guard let cachedData = cacheProvider.retrieve(),
              cachedData.base == baseCurrency,
              !cacheProvider.isExpired() else {
            return nil
        }
        
        return cachedData
    }
    
    /// Setup network connectivity monitoring
    /// Why monitoring: Enables offline-aware behavior and UI indicators
    private func setupNetworkMonitoring() {
        networkProvider.networkStatusPublisher
            .receive(on: DispatchQueue.main)
            .map { !$0 } // Invert: networkStatusPublisher = connected, isOffline = !connected
            .assign(to: \.isOffline, on: self)
            .store(in: &cancellables)
    }
    
    /// Load initial data from cache
    /// Why initial load: Provides immediate data availability for better UX
    private func loadInitialData() {
        if let cachedData = cacheProvider.retrieve() {
            DispatchQueue.main.async {
                self.exchangeRateData = cachedData
                
                // Check if cache is expired and we need fresh data
                if self.cacheProvider.isExpired() && !self.isOffline {
                    // Fetch fresh data in background
                    Task {
                        try? await self.fetchExchangeRates(
                            baseCurrency: cachedData.base,
                            forceRefresh: true
                        )
                    }
                }
            }
        }
    }
}

// MARK: - Supporting Types

/// Response format for internal server API
/// Why separate type: Internal server might use different naming conventions
private struct InternalServerResponse: Codable {
    let baseCurrency: String
    let lastUpdated: Date
    let exchangeRates: [String: Double]
    let cacheExpiresAt: Date?
    
    enum CodingKeys: String, CodingKey {
        case baseCurrency = "base_currency"
        case lastUpdated = "last_updated"
        case exchangeRates = "exchange_rates"
        case cacheExpiresAt = "cache_expires_at"
    }
}

/// Specific errors for exchange rate operations
/// Why specific errors: Enables appropriate error handling and user messaging
enum ExchangeRateError: LocalizedError {
    case invalidConfiguration
    case noNetworkConnection
    case invalidResponse
    case apiKeyMissing
    case rateLimitExceeded
    
    var errorDescription: String? {
        switch self {
        case .invalidConfiguration:
            return "Invalid API configuration. Please check your settings."
        case .noNetworkConnection:
            return "No internet connection available."
        case .invalidResponse:
            return "Received invalid response from server."
        case .apiKeyMissing:
            return "API key is required but not configured."
        case .rateLimitExceeded:
            return "API rate limit exceeded. Please try again later."
        }
    }
}