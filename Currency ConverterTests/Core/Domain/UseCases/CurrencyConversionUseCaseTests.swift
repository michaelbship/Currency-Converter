//
//  CurrencyConversionUseCaseTests.swift
//  Currency ConverterTests
//
//  Tests for the currency conversion use case (business logic coordinator)
//

import Testing
import Foundation
import Combine
@testable import Currency_Converter

@Suite("Currency Conversion Use Case Tests")
struct CurrencyConversionUseCaseTests {
    
    // MARK: - Test Doubles
    
    class MockExchangeRateProvider: ExchangeRateProviderProtocol {
        var exchangeRateDataPublisher: AnyPublisher<ExchangeRateData?, Never> { $exchangeRateData.eraseToAnyPublisher() }
        var isLoadingPublisher: AnyPublisher<Bool, Never> { $isLoading.eraseToAnyPublisher() }
        var errorPublisher: AnyPublisher<String?, Never> { $error.eraseToAnyPublisher() }
        var isOfflinePublisher: AnyPublisher<Bool, Never> { $isOffline.eraseToAnyPublisher() }
        var isUsingSlowDataPublisher: AnyPublisher<Bool, Never> { $isUsingSlowData.eraseToAnyPublisher() }
        
        @Published var exchangeRateData: ExchangeRateData?
        @Published var isLoading: Bool = false
        @Published var error: String?
        @Published var isOffline: Bool = false
        @Published var isUsingSlowData: Bool = true
        
        var shouldFailFetch = false
        var fetchCallCount = 0
        
        func fetchExchangeRates(baseCurrency: String, forceRefresh: Bool) async throws -> ExchangeRateData {
            fetchCallCount += 1
            
            if shouldFailFetch {
                throw NSError(domain: "TestError", code: 1, userInfo: [NSLocalizedDescriptionKey: "Mock fetch failure"])
            }
            
            let mockData = ExchangeRateData(
                base: baseCurrency,
                date: "2024-01-01",
                rates: [
                    "USD": 1.0,
                    "EUR": 0.85,
                    "GBP": 0.73,
                    "JPY": 110.0,
                    "BTC": 0.000025
                ],
                timestamp: Date()
            )
            
            await MainActor.run {
                self.exchangeRateData = mockData
            }
            
            return mockData
        }
        
        func getCurrentData() -> ExchangeRateData? {
            return exchangeRateData
        }
    }
    
    class MockCurrencyConverter: CurrencyConversionProtocol {
        var shouldFailConversion = false
        
        func convert(amount: Decimal, from fromCurrency: String, to toCurrency: String, using rates: [String: Double]) -> Decimal? {
            if shouldFailConversion { return nil }
            
            guard let fromRate = rates[fromCurrency],
                  let toRate = rates[toCurrency],
                  fromRate > 0 else {
                return nil
            }
            
            return amount * Decimal(toRate / fromRate)
        }
        
        func formatCurrency(_ amount: Decimal, currency: String) -> String {
            return "\(amount) \(currency)"
        }
        
        func formatNumberForInput(_ amount: Decimal) -> String {
            return "\(amount)"
        }
        
        func getCurrencyInfo(for currencyCode: String) -> CurrencyInfo {
            return CurrencyInfo(code: currencyCode, name: "Test Currency", symbol: "T", emoji: "💰")
        }
    }
    
    class MockAnalyticsProvider: AnalyticsProviderProtocol {
        var trackedConversions: [(from: String, to: String, amount: Decimal)] = []
        var trackedAPIUsage: [(provider: String, cached: Bool)] = []
        var trackedErrors: [(error: Error, context: String)] = []
        
        func trackConversion(from fromCurrency: String, to toCurrency: String, amount: Decimal) {
            trackedConversions.append((from: fromCurrency, to: toCurrency, amount: amount))
        }
        
        func trackAPIUsage(provider: String, cached: Bool) {
            trackedAPIUsage.append((provider: provider, cached: cached))
        }
        
        func trackError(_ error: Error, context: String) {
            trackedErrors.append((error: error, context: context))
        }
    }
    
    class MockConfiguration: ConfigurationProviderProtocol {
        func getExchangeRateURL(baseCurrency: String) -> URL? {
            return URL(string: "https://mock.api.com/rates/\(baseCurrency)")
        }
        func getAPIKey() -> String? { "test-key" }
        func getCacheExpiryDuration() -> TimeInterval { 3600 }
        func getNetworkTimeout() -> TimeInterval { 30 }
        func isFeatureEnabled(_ feature: String) -> Bool { true }
        func shouldUseInternalServer() -> Bool { false }
        func getAnalyticsProvider() -> String? { "mock" }
        func validateConfiguration() -> [String] { [] }
    }
    
    // MARK: - Test Setup
    
    func createUseCase() -> (CurrencyConversionUseCase, MockExchangeRateProvider, MockCurrencyConverter, MockAnalyticsProvider) {
        let mockProvider = MockExchangeRateProvider()
        let mockConverter = MockCurrencyConverter()
        let mockAnalytics = MockAnalyticsProvider()
        let mockConfig = MockConfiguration()
        
        let useCase = CurrencyConversionUseCase(
            exchangeRateProvider: mockProvider,
            currencyConverter: mockConverter,
            analyticsProvider: mockAnalytics,
            configuration: mockConfig
        )
        
        return (useCase, mockProvider, mockConverter, mockAnalytics)
    }
    
    // MARK: - Exchange Rate Fetching Tests
    
    @Test("Fetches exchange rates successfully")
    func fetchExchangeRatesSuccess() async throws {
        let (useCase, mockProvider, _, mockAnalytics) = createUseCase()
        
        await useCase.fetchExchangeRates(baseCurrency: "USD")
        
        #expect(mockProvider.fetchCallCount == 1, "Should call fetch once")
        #expect(useCase.currentExchangeData != nil, "Should have exchange data")
        #expect(useCase.currentExchangeData?.base == "USD", "Should have correct base currency")
        #expect(mockAnalytics.trackedAPIUsage.count == 1, "Should track API usage")
    }
    
    @Test("Handles exchange rate fetch failure")
    func fetchExchangeRatesFailure() async throws {
        let (useCase, mockProvider, _, mockAnalytics) = createUseCase()
        mockProvider.shouldFailFetch = true
        
        await useCase.fetchExchangeRates(baseCurrency: "USD")
        
        #expect(mockProvider.fetchCallCount == 1, "Should attempt fetch")
        #expect(useCase.errorMessage != nil, "Should have error message")
        #expect(mockAnalytics.trackedErrors.count == 1, "Should track error")
    }
    
    // MARK: - Currency Conversion Tests
    
    @Test("Converts currency successfully")
    func convertCurrencySuccess() async throws {
        let (useCase, _, _, mockAnalytics) = createUseCase()
        
        // Setup exchange rate data
        await useCase.fetchExchangeRates(baseCurrency: "USD")
        
        let result = useCase.convertCurrency(amount: 100.0, from: "USD", to: "EUR")
        
        switch result {
        case .success(let data):
            #expect(data.originalAmount == 100.0)
            #expect(data.fromCurrency == "USD")
            #expect(data.toCurrency == "EUR")
            #expect(data.convertedAmount == 85.0, "100 USD should convert to 85 EUR")
        case .failure:
            Issue.record("Conversion should succeed")
        }
        
        #expect(mockAnalytics.trackedConversions.count == 1, "Should track conversion")
    }
    
    @Test("Handles same currency conversion")
    func sameCurrencyConversion() {
        let (useCase, _, _, _) = createUseCase()
        
        let result = useCase.convertCurrency(amount: 100.0, from: "USD", to: "USD")
        
        switch result {
        case .success(let data):
            #expect(data.originalAmount == 100.0)
            #expect(data.convertedAmount == 100.0)
            #expect(data.exchangeRate == 1.0)
        case .failure:
            Issue.record("Same currency conversion should succeed")
        }
    }
    
    @Test("Handles invalid amount")
    func invalidAmount() {
        let (useCase, _, _, _) = createUseCase()
        
        let result = useCase.convertCurrency(amount: -10.0, from: "USD", to: "EUR")
        
        switch result {
        case .success:
            Issue.record("Should fail for negative amount")
        case .failure(let error):
            #expect(error == .invalidAmount, "Should return invalid amount error")
        }
    }
    
    @Test("Handles missing exchange rate data")
    func missingExchangeRateData() {
        let (useCase, _, _, _) = createUseCase()
        
        let result = useCase.convertCurrency(amount: 100.0, from: "USD", to: "EUR")
        
        switch result {
        case .success:
            Issue.record("Should fail when no exchange rate data")
        case .failure(let error):
            #expect(error == .noExchangeRateData, "Should return no data error")
        }
    }
    
    @Test("Handles conversion failure")
    func conversionFailure() async throws {
        let (useCase, _, mockConverter, _) = createUseCase()
        
        // Setup data but make converter fail
        await useCase.fetchExchangeRates(baseCurrency: "USD")
        mockConverter.shouldFailConversion = true
        
        let result = useCase.convertCurrency(amount: 100.0, from: "USD", to: "EUR")
        
        switch result {
        case .success:
            Issue.record("Should fail when converter returns nil")
        case .failure(let error):
            #expect(error == .conversionFailed, "Should return conversion failed error")
        }
    }
    
    // MARK: - Data Staleness Tests
    
    @Test("Detects stale data")
    func detectsStaleData() async throws {
        let (useCase, mockProvider, _, _) = createUseCase()
        
        // Set old timestamp
        let oldData = ExchangeRateData(
            base: "USD",
            date: "2024-01-01",
            rates: ["USD": 1.0, "EUR": 0.85],
            timestamp: Date().addingTimeInterval(-7200) // 2 hours ago
        )
        await MainActor.run {
            mockProvider.exchangeRateData = oldData
        }
        
        #expect(useCase.isDataStale(), "Should detect stale data")
    }
    
    @Test("Detects fresh data")
    func detectsFreshData() async throws {
        let (useCase, _, _, _) = createUseCase()
        
        // Fresh data
        await useCase.fetchExchangeRates(baseCurrency: "USD")
        
        #expect(!useCase.isDataStale(), "Should detect fresh data")
    }
    
    // MARK: - Currency Info Tests
    
    @Test("Returns available currencies from curated list only")
    func returnsAvailableCurrencies() {
        let (useCase, _, _, _) = createUseCase()
        
        let currencies = useCase.getAvailableCurrencies()
        let supportedCodes = CurrencyInfo.supportedCurrencies.map { $0.code }.sorted()
        
        #expect(!currencies.isEmpty, "Should return available currencies")
        #expect(currencies.contains("USD"), "Should include USD")
        #expect(currencies.contains("EUR"), "Should include EUR")
        #expect(currencies.contains("BTC"), "Should include BTC")
        
        // CRITICAL: Should ONLY return currencies from supportedCurrencies list
        #expect(currencies == supportedCodes, "Should return exactly the supported currencies, nothing more")
        
        // Should never include random API currencies like AFN, ALL, AMD
        #expect(!currencies.contains("AFN"), "Should NOT include AFN from API")
        #expect(!currencies.contains("ALL"), "Should NOT include ALL from API") 
        #expect(!currencies.contains("AMD"), "Should NOT include AMD from API")
    }
    
    @Test("Formats currency")
    func formatsCurrency() {
        let (useCase, _, _, _) = createUseCase()
        
        let formatted = useCase.formatCurrency(100.0, currency: "USD")
        
        #expect(formatted.contains("100"), "Should contain amount")
        #expect(formatted.contains("USD"), "Should contain currency")
    }
    
    @Test("Gets currency info")
    func getCurrencyInfo() {
        let (useCase, _, _, _) = createUseCase()
        
        let info = useCase.getCurrencyInfo(for: "USD")
        
        #expect(info.code == "USD")
        #expect(!info.name.isEmpty)
    }
}