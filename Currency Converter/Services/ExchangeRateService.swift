import Foundation
import Combine
import Network

class ExchangeRateService: ObservableObject {
    static let shared = ExchangeRateService()
    
    private let baseURL = "https://open.er-api.com/v6/latest"
    private let cacheKey = "cached_exchange_rates"
    private let cacheExpiryKey = "cache_expiry_time"
    private let cacheExpiryInterval: TimeInterval = 86400 // 24 hours (daily cache)
    
    @Published var exchangeRateData: ExchangeRateData?
    @Published var isLoading = false
    @Published var error: String?
    @Published var isOffline = false // Track offline state for UI indicators
    
    private var cancellables = Set<AnyCancellable>()
    private let session: URLSession
    private let networkMonitor = NWPathMonitor() // Monitor network connectivity
    private let networkQueue = DispatchQueue(label: "NetworkMonitor")
    
    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 30
        self.session = URLSession(configuration: config)
        
        // Why load cached data first: Ensures the app has exchange rate data immediately
        // even if network is slow or unavailable. Critical for offline functionality.
        loadCachedData()
        
        // Why monitor network: Allows us to show offline indicators and prevent
        // unnecessary API calls when the device has no internet connection.
        startNetworkMonitoring()
        
        // Removed startPeriodicUpdates() - Why: Wasteful background fetching was using
        // 1,440 API calls per user per day. Exchange rates don't change every minute.
    }
    
    func fetchExchangeRates(baseCurrency: String = "USD", forceRefresh: Bool = false) {
        guard !isLoading else { return }
        
        // Why check cache first: Reduces API usage and provides instant response.
        // We use cached data unless user explicitly requests refresh or cache is expired.
        if !forceRefresh,
           let cachedData = getCachedData(), 
           cachedData.base == baseCurrency,
           !isCacheExpired() {
            self.exchangeRateData = cachedData
            return
        }
        
        // Why check offline status: Don't waste time trying to fetch when offline.
        // Instead, gracefully fall back to cached data (even if "expired").
        if isOffline {
            // Use cached data even if expired - better than no data
            if let cachedData = getCachedData(), cachedData.base == baseCurrency {
                self.exchangeRateData = cachedData
                self.error = "Using offline data"
            }
            return
        }
        
        isLoading = true
        error = nil
        
        guard let url = URL(string: "\(baseURL)/\(baseCurrency)") else {
            handleError("Invalid URL")
            return
        }
        
        session.dataTaskPublisher(for: url)
            .map { $0.data }
            .decode(type: ExchangeRateResponse.self, decoder: JSONDecoder())
            .map { response in
                ExchangeRateData(
                    base: response.baseCode,
                    date: response.timeLastUpdateUTC ?? "",
                    rates: response.rates,
                    timestamp: Date(timeIntervalSince1970: response.timeLastUpdateUnix)
                )
            }
            .receive(on: DispatchQueue.main)
            .sink(
                receiveCompletion: { [weak self] completion in
                    self?.isLoading = false
                    if case .failure(let error) = completion {
                        self?.handleNetworkError(error)
                    }
                },
                receiveValue: { [weak self] data in
                    self?.exchangeRateData = data
                    self?.cacheData(data)
                    self?.error = nil
                }
            )
            .store(in: &cancellables)
    }
    
    private func handleNetworkError(_ error: Error) {
        // Try to use cached data as fallback
        if let cachedData = getCachedData() {
            self.exchangeRateData = cachedData
            self.error = "Using cached data. Unable to fetch latest rates."
        } else {
            // Use fallback static data
            let fallbackData = createFallbackData()
            self.exchangeRateData = fallbackData
            self.error = "Using offline data. Check your internet connection."
        }
    }
    
    private func handleError(_ message: String) {
        isLoading = false
        error = message
        
        // Try cached data as fallback
        if exchangeRateData == nil {
            if let cachedData = getCachedData() {
                exchangeRateData = cachedData
            } else {
                exchangeRateData = createFallbackData()
            }
        }
    }
    
    private func createFallbackData() -> ExchangeRateData {
        let formatter = ISO8601DateFormatter()
        return ExchangeRateData(
            base: "USD",
            date: formatter.string(from: Date()),
            rates: [
                "USD": 1.0,
                "EUR": 0.85,
                "GBP": 0.75,
                "JPY": 110.0,
                "CAD": 1.25,
                "AUD": 1.35,
                "CHF": 0.92,
                "CNY": 6.45,
                "INR": 73.5,
                "BRL": 5.25,
                "RUB": 73.0,
                "KRW": 1170.0,
                "MXN": 20.0,
                "SGD": 1.35,
                "HKD": 7.78,
                "SEK": 8.5,
                "NOK": 8.8,
                "ZAR": 15.0
            ],
            timestamp: Date()
        )
    }
    
    private func cacheData(_ data: ExchangeRateData) {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            
            let cacheData = CachedExchangeRateData(
                base: data.base,
                date: data.date,
                rates: data.rates,
                timestamp: data.timestamp
            )
            
            let encodedData = try encoder.encode(cacheData)
            UserDefaults.standard.set(encodedData, forKey: cacheKey)
            UserDefaults.standard.set(Date(), forKey: cacheExpiryKey)
        } catch {
            print("Failed to cache exchange rate data: \(error)")
        }
    }
    
    private func getCachedData() -> ExchangeRateData? {
        guard let cachedData = UserDefaults.standard.data(forKey: cacheKey) else {
            return nil
        }
        
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            
            let cached = try decoder.decode(CachedExchangeRateData.self, from: cachedData)
            return ExchangeRateData(
                base: cached.base,
                date: cached.date,
                rates: cached.rates,
                timestamp: cached.timestamp
            )
        } catch {
            print("Failed to decode cached data: \(error)")
            return nil
        }
    }
    
    private func isCacheExpired() -> Bool {
        guard let cacheTime = UserDefaults.standard.object(forKey: cacheExpiryKey) as? Date else {
            return true
        }
        return Date().timeIntervalSince(cacheTime) > cacheExpiryInterval
    }
    
    private func loadCachedData() {
        // Why load cached data: Provides immediate data availability for offline use
        // and faster app startup. Even if cache is expired, we load it first.
        if let cachedData = getCachedData() {
            self.exchangeRateData = cachedData
            
            // Why check expiry: Only fetch fresh data if cache is old AND we're online
            if isCacheExpired() && !isOffline {
                fetchExchangeRates(baseCurrency: cachedData.base)
            }
        } else {
            // Why fetch on first run: No cached data means we need initial data
            // (but only if we're online)
            if !isOffline {
                fetchExchangeRates()
            }
        }
    }
    
    private func startNetworkMonitoring() {
        // Why monitor network: Enables offline-aware behavior and UI indicators
        networkMonitor.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async {
                self?.isOffline = (path.status != .satisfied)
            }
        }
        networkMonitor.start(queue: networkQueue)
    }
    
}

private struct CachedExchangeRateData: Codable {
    let base: String
    let date: String
    let rates: [String: Double]
    let timestamp: Date
}