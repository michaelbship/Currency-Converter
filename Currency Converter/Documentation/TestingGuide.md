# Currency Converter - Testing Guide

## Overview

This guide explains how to test the modular Currency Converter architecture. The dependency injection system makes every component testable in isolation.

## Testing Philosophy

### Why This Testing Approach

1. **Isolation**: Each component tested independently with mocked dependencies
2. **Fast Execution**: Unit tests run quickly without network or file system operations
3. **Deterministic**: Tests produce consistent results regardless of external conditions
4. **Comprehensive Coverage**: Business logic, data access, network operations, and UI all testable

### Test Categories

1. **Unit Tests**: Test individual components in isolation
2. **Integration Tests**: Test component interactions
3. **UI Tests**: Test complete user workflows
4. **Performance Tests**: Test under load and poor network conditions

## Unit Testing Examples

### Testing Use Cases

```swift
import XCTest
@testable import Currency_Converter

class CurrencyConversionUseCaseTests: XCTestCase {
    
    // Why these properties: Set up test dependencies that can be configured per test
    private var mockExchangeRateProvider: MockExchangeRateProvider!
    private var mockCurrencyConverter: MockCurrencyConverter!
    private var mockAnalytics: MockAnalyticsProvider!
    private var useCase: CurrencyConversionUseCase!
    
    override func setUp() {
        super.setUp()
        
        // Why create fresh mocks: Ensures each test starts with clean state
        mockExchangeRateProvider = MockExchangeRateProvider()
        mockCurrencyConverter = MockCurrencyConverter()
        mockAnalytics = MockAnalyticsProvider()
        
        useCase = CurrencyConversionUseCase(
            exchangeRateProvider: mockExchangeRateProvider,
            currencyConverter: mockCurrencyConverter,
            analyticsProvider: mockAnalytics
        )
    }
    
    func testConvertCurrency_ValidInput_ReturnsSuccess() {
        // Given: Mock exchange rate data
        let mockRates = ["USD": 1.0, "EUR": 0.85, "GBP": 0.75]
        let mockData = ExchangeRateData(
            base: "USD",
            date: "2024-01-01",
            rates: mockRates,
            timestamp: Date()
        )
        mockExchangeRateProvider.mockExchangeData = mockData
        mockCurrencyConverter.mockConversionResult = 85.0
        
        // When: Convert currency
        let result = useCase.convertCurrency(
            amount: 100,
            from: "USD",
            to: "EUR"
        )
        
        // Then: Should return successful conversion
        switch result {
        case .success(let conversionData):
            XCTAssertEqual(conversionData.convertedAmount, 85.0)
            XCTAssertEqual(conversionData.fromCurrency, "USD")
            XCTAssertEqual(conversionData.toCurrency, "EUR")
        case .failure:
            XCTFail("Expected successful conversion")
        }
        
        // Verify analytics tracking
        XCTAssertTrue(mockAnalytics.didTrackConversion)
    }
    
    func testConvertCurrency_NoExchangeData_ReturnsFailure() {
        // Given: No exchange rate data
        mockExchangeRateProvider.mockExchangeData = nil
        
        // When: Convert currency
        let result = useCase.convertCurrency(
            amount: 100,
            from: "USD",
            to: "EUR"
        )
        
        // Then: Should return failure
        switch result {
        case .success:
            XCTFail("Expected failure due to missing data")
        case .failure(let error):
            XCTAssertEqual(error, .noExchangeRateData)
        }
    }
}
```

### Testing Repositories

```swift
class ExchangeRateRepositoryTests: XCTestCase {
    
    private var mockNetwork: MockNetworkProvider!
    private var mockCache: MockCacheProvider!
    private var mockConfig: MockConfigurationProvider!
    private var repository: ExchangeRateRepository!
    
    override func setUp() {
        super.setUp()
        
        mockNetwork = MockNetworkProvider()
        mockCache = MockCacheProvider()
        mockConfig = MockConfigurationProvider()
        
        repository = ExchangeRateRepository(
            networkProvider: mockNetwork,
            cacheProvider: mockCache,
            configuration: mockConfig
        )
    }
    
    func testFetchExchangeRates_CacheHit_ReturnsCachedData() async throws {
        // Given: Valid cached data
        let cachedData = ExchangeRateData(
            base: "USD",
            date: "2024-01-01",
            rates: ["EUR": 0.85],
            timestamp: Date()
        )
        mockCache.mockRetrieveResult = cachedData
        mockCache.mockIsExpired = false
        
        // When: Fetch exchange rates
        let result = try await repository.fetchExchangeRates(
            baseCurrency: "USD",
            forceRefresh: false
        )
        
        // Then: Should return cached data without network call
        XCTAssertEqual(result.base, "USD")
        XCTAssertEqual(result.rates["EUR"], 0.85)
        XCTAssertFalse(mockNetwork.didPerformRequest)
    }
    
    func testFetchExchangeRates_NetworkSuccess_CachesAndReturnsData() async throws {
        // Given: No cached data, successful network response
        mockCache.mockRetrieveResult = nil
        mockNetwork.setNetworkAvailable(true)
        
        let mockResponseData = """
        {
            "base_code": "USD",
            "time_last_update_unix": 1640995200,
            "rates": {"EUR": 0.85, "GBP": 0.75}
        }
        """.data(using: .utf8)!
        
        mockNetwork.setMockResponse(
            for: "https://test.api.com/USD",
            response: .init(data: mockResponseData)
        )
        
        // When: Fetch exchange rates
        let result = try await repository.fetchExchangeRates(
            baseCurrency: "USD",
            forceRefresh: false
        )
        
        // Then: Should fetch from network and cache result
        XCTAssertEqual(result.base, "USD")
        XCTAssertEqual(result.rates["EUR"], 0.85)
        XCTAssertTrue(mockNetwork.didPerformRequest)
        XCTAssertTrue(mockCache.didStore)
    }
    
    func testFetchExchangeRates_OfflineWithCache_ReturnsCachedData() async throws {
        // Given: Offline with cached data
        let cachedData = ExchangeRateData(
            base: "USD",
            date: "2024-01-01",
            rates: ["EUR": 0.85],
            timestamp: Date()
        )
        mockCache.mockRetrieveResult = cachedData
        mockNetwork.setNetworkAvailable(false)
        
        // When: Fetch exchange rates
        let result = try await repository.fetchExchangeRates(
            baseCurrency: "USD",
            forceRefresh: false
        )
        
        // Then: Should return cached data
        XCTAssertEqual(result.base, "USD")
        XCTAssertFalse(mockNetwork.didPerformRequest)
    }
}
```

### Testing View Models

```swift
class CurrencyConverterViewModelTests: XCTestCase {
    
    private var mockUseCase: MockCurrencyConversionUseCase!
    private var mockAnalytics: MockAnalyticsProvider!
    private var viewModel: CurrencyConverterViewModel!
    
    override func setUp() {
        super.setUp()
        
        mockUseCase = MockCurrencyConversionUseCase()
        mockAnalytics = MockAnalyticsProvider()
        
        viewModel = CurrencyConverterViewModel(
            conversionUseCase: mockUseCase,
            analyticsProvider: mockAnalytics
        )
    }
    
    func testFromAmountChange_ValidAmount_UpdatesToAmount() {
        // Given: Mock successful conversion
        let conversionData = ConversionData(
            originalAmount: 100,
            convertedAmount: 85,
            fromCurrency: "USD",
            toCurrency: "EUR",
            exchangeRate: 0.85,
            timestamp: Date()
        )
        mockUseCase.mockConversionResult = .success(conversionData)
        
        // When: Update from amount
        viewModel.fromAmount = 100
        
        // Then: Should update to amount
        // Note: In real test, you'd need to handle async updates
        XCTAssertEqual(viewModel.toAmount, 85)
    }
    
    func testSwapCurrencies_ValidCurrencies_SwapsAmountsAndCurrencies() {
        // Given: Initial state
        viewModel.fromCurrency = "USD"
        viewModel.toCurrency = "EUR"
        viewModel.fromAmount = 100
        viewModel.toAmount = 85
        
        // When: Swap currencies
        viewModel.swapCurrencies()
        
        // Then: Should swap everything
        XCTAssertEqual(viewModel.fromCurrency, "EUR")
        XCTAssertEqual(viewModel.toCurrency, "USD")
        XCTAssertEqual(viewModel.fromAmount, 85)
        XCTAssertEqual(viewModel.toAmount, 100)
    }
}
```

## Mock Implementations

### Mock Exchange Rate Provider

```swift
class MockExchangeRateProvider: ExchangeRateProviderProtocol {
    
    // Why these properties: Control mock behavior from tests
    var mockExchangeData: ExchangeRateData?
    var mockIsLoading = false
    var mockError: String?
    var mockIsOffline = false
    
    var didFetchExchangeRates = false
    var lastBaseCurrency: String?
    var lastForceRefresh: Bool?
    
    // Publishers for reactive behavior
    private let exchangeDataSubject = CurrentValueSubject<ExchangeRateData?, Never>(nil)
    private let loadingSubject = CurrentValueSubject<Bool, Never>(false)
    private let errorSubject = CurrentValueSubject<String?, Never>(nil)
    private let offlineSubject = CurrentValueSubject<Bool, Never>(false)
    
    var exchangeRateDataPublisher: AnyPublisher<ExchangeRateData?, Never> {
        exchangeDataSubject.eraseToAnyPublisher()
    }
    
    var isLoadingPublisher: AnyPublisher<Bool, Never> {
        loadingSubject.eraseToAnyPublisher()
    }
    
    var errorPublisher: AnyPublisher<String?, Never> {
        errorSubject.eraseToAnyPublisher()
    }
    
    var isOfflinePublisher: AnyPublisher<Bool, Never> {
        offlineSubject.eraseToAnyPublisher()
    }
    
    var isUsingSlowDataPublisher: AnyPublisher<Bool, Never> {
        Just(true).eraseToAnyPublisher() // Mock always shows slow data
    }
    
    func fetchExchangeRates(baseCurrency: String, forceRefresh: Bool) async throws -> ExchangeRateData {
        didFetchExchangeRates = true
        lastBaseCurrency = baseCurrency
        lastForceRefresh = forceRefresh
        
        loadingSubject.send(true)
        
        // Simulate network delay
        try await Task.sleep(nanoseconds: 100_000_000) // 0.1 seconds
        
        loadingSubject.send(false)
        
        if let data = mockExchangeData {
            exchangeDataSubject.send(data)
            return data
        } else {
            let error = ExchangeRateError.noNetworkConnection
            errorSubject.send(error.localizedDescription)
            throw error
        }
    }
    
    func getCurrentData() -> ExchangeRateData? {
        return mockExchangeData
    }
}
```

### Mock Network Provider

```swift
class MockNetworkProvider: NetworkProviderProtocol {
    
    private var mockResponses: [String: MockResponse] = [:]
    private var simulatedNetworkAvailable = true
    private let networkStatusSubject = CurrentValueSubject<Bool, Never>(true)
    
    var didPerformRequest = false
    var lastRequest: URLRequest?
    
    var networkStatusPublisher: AnyPublisher<Bool, Never> {
        networkStatusSubject.eraseToAnyPublisher()
    }
    
    func setMockResponse(for url: String, response: MockResponse) {
        mockResponses[url] = response
    }
    
    func setNetworkAvailable(_ available: Bool) {
        simulatedNetworkAvailable = available
        networkStatusSubject.send(available)
    }
    
    func performRequest(_ request: URLRequest) async throws -> Data {
        didPerformRequest = true
        lastRequest = request
        
        guard simulatedNetworkAvailable else {
            throw NetworkError.noConnection
        }
        
        guard let url = request.url?.absoluteString,
              let mockResponse = mockResponses[url] else {
            throw NetworkError.notFound
        }
        
        if mockResponse.delay > 0 {
            try await Task.sleep(nanoseconds: UInt64(mockResponse.delay * 1_000_000_000))
        }
        
        if let error = mockResponse.error {
            throw error
        }
        
        return mockResponse.data
    }
    
    func isNetworkAvailable() -> Bool {
        return simulatedNetworkAvailable
    }
}
```

## Integration Testing

### Testing Component Interactions

```swift
class CurrencyConversionIntegrationTests: XCTestCase {
    
    func testFullConversionFlow_WithMockNetwork_ReturnsCorrectResult() async throws {
        // Given: Set up full dependency chain with mocks
        let mockNetwork = MockNetworkProvider()
        let memoryCache = MemoryCacheProvider()
        let config = MockConfigurationProvider()
        
        // Configure mock network response
        let mockResponseData = """
        {
            "base_code": "USD",
            "time_last_update_unix": 1640995200,
            "rates": {"USD": 1.0, "EUR": 0.85, "GBP": 0.75}
        }
        """.data(using: .utf8)!
        
        mockNetwork.setMockResponse(
            for: config.getExchangeRateURL(baseCurrency: "USD")!.absoluteString,
            response: .init(data: mockResponseData)
        )
        
        // Create real dependencies with mocks
        let repository = ExchangeRateRepository(
            networkProvider: mockNetwork,
            cacheProvider: memoryCache,
            configuration: config
        )
        
        let converter = CurrencyConversionService.shared
        
        let useCase = CurrencyConversionUseCase(
            exchangeRateProvider: repository,
            currencyConverter: converter,
            configuration: config
        )
        
        // When: Fetch rates and convert
        await useCase.fetchExchangeRates(baseCurrency: "USD")
        let result = useCase.convertCurrency(amount: 100, from: "USD", to: "EUR")
        
        // Then: Should return correct conversion
        switch result {
        case .success(let conversionData):
            XCTAssertEqual(conversionData.convertedAmount, 85.0, accuracy: 0.01)
        case .failure:
            XCTFail("Expected successful conversion")
        }
    }
}
```

## Performance Testing

### Testing Under Load

```swift
class CurrencyConversionPerformanceTests: XCTestCase {
    
    func testConversionPerformance_MultipleConversions_CompletesQuickly() {
        // Given: Use case with real dependencies
        let useCase = DependencyContainer.shared.getCurrencyConversionUseCase()
        
        // Mock exchange rate data
        let mockData = ExchangeRateData(
            base: "USD",
            date: "2024-01-01",
            rates: generateLargeRatesDict(), // 150+ currency pairs
            timestamp: Date()
        )
        
        measure {
            // When: Perform many conversions
            for i in 1...1000 {
                let amount = Decimal(i)
                _ = useCase.convertCurrency(amount: amount, from: "USD", to: "EUR")
            }
        }
    }
    
    func testCachePerformance_RepeatedAccess_MaintainsSpeed() {
        // Given: Cache with data
        let cache = UserDefaultsCacheProvider()
        let testData = ExchangeRateData(
            base: "USD",
            date: "2024-01-01",
            rates: generateLargeRatesDict(),
            timestamp: Date()
        )
        
        try! cache.store(testData)
        
        measure {
            // When: Access cache repeatedly
            for _ in 1...1000 {
                _ = cache.retrieve()
            }
        }
    }
}
```

## UI Testing

### Testing Complete Workflows

```swift
class CurrencyConverterUITests: XCTestCase {
    
    var app: XCUIApplication!
    
    override func setUp() {
        super.setUp()
        
        app = XCUIApplication()
        
        // Why launch arguments: Configure app for testing
        app.launchArguments = [
            "UI_TESTING",
            "USE_MOCK_NETWORK",
            "DISABLE_ANIMATIONS"
        ]
        
        app.launch()
    }
    
    func testCurrencyConversion_ValidInput_ShowsCorrectResult() {
        // Given: App is launched
        
        // When: Enter amount and select currencies
        let fromAmountField = app.textFields["fromAmountField"]
        fromAmountField.tap()
        fromAmountField.typeText("100")
        
        let fromCurrencyButton = app.buttons["fromCurrencySelector"]
        fromCurrencyButton.tap()
        app.buttons["USD"].tap()
        
        let toCurrencyButton = app.buttons["toCurrencySelector"]
        toCurrencyButton.tap()
        app.buttons["EUR"].tap()
        
        // Then: Should show converted amount
        let toAmountField = app.textFields["toAmountField"]
        XCTAssertTrue(toAmountField.value as? String != "0")
    }
    
    func testOfflineMode_NoNetwork_ShowsOfflineIndicator() {
        // Given: Simulate offline mode
        // (This would require additional mock setup)
        
        // When: App goes offline
        
        // Then: Should show offline indicator
        let offlineIndicator = app.images["wifi.slash"]
        XCTAssertTrue(offlineIndicator.exists)
    }
}
```

## Test Utilities

### Helper Functions

```swift
extension XCTestCase {
    
    /// Create test exchange rate data with common currency pairs
    /// Why helper: Reduces boilerplate in tests
    func createTestExchangeRateData(
        baseCurrency: String = "USD",
        timestamp: Date = Date()
    ) -> ExchangeRateData {
        let rates = [
            "USD": 1.0,
            "EUR": 0.85,
            "GBP": 0.75,
            "JPY": 110.0,
            "CAD": 1.25,
            "AUD": 1.35
        ]
        
        return ExchangeRateData(
            base: baseCurrency,
            date: ISO8601DateFormatter().string(from: timestamp),
            rates: rates,
            timestamp: timestamp
        )
    }
    
    /// Wait for async operations to complete
    /// Why helper: Common pattern for testing async code
    func waitForAsync(timeout: TimeInterval = 1.0) async {
        try? await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
    }
    
    /// Assert decimal values with tolerance
    /// Why helper: Floating point comparisons need tolerance
    func XCTAssertDecimalEqual(
        _ expression1: Decimal,
        _ expression2: Decimal,
        accuracy: Decimal = 0.01,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let difference = abs(expression1 - expression2)
        XCTAssertTrue(
            difference <= accuracy,
            "Expected \(expression1) to equal \(expression2) within \(accuracy)",
            file: file,
            line: line
        )
    }
}
```

## Test Configuration

### Test Scheme Setup

```xml
<!-- Test-specific configuration -->
<key>USE_MOCK_NETWORK</key>
<string>true</string>

<key>USE_MEMORY_CACHE</key>
<string>true</string>

<key>DISABLE_ANALYTICS</key>
<string>true</string>

<key>ENABLE_DEBUG_LOGGING</key>
<string>true</string>
```

### Test Data Setup

```swift
class TestDataSetup {
    
    static func setupMockContainer() -> DependencyContainer {
        let container = DependencyContainer.shared
        container.reset()
        
        // Register mock dependencies
        container.registerMock(
            NetworkProviderProtocol.self,
            instance: MockNetworkProvider()
        )
        
        container.registerMock(
            CacheProviderProtocol.self,
            instance: MemoryCacheProvider()
        )
        
        return container
    }
}
```

## Best Practices

### Test Organization

1. **Group by Component**: Separate test files for each major component
2. **Clear Naming**: Test names describe scenario and expected outcome
3. **Setup/Teardown**: Consistent setup and cleanup in each test file
4. **Mock Management**: Fresh mocks for each test to avoid interference

### Test Data

1. **Realistic Data**: Use realistic currency codes and exchange rates
2. **Edge Cases**: Test with zero amounts, invalid currencies, network failures
3. **Boundary Conditions**: Test with very large/small amounts
4. **Error Scenarios**: Test all error paths and failure modes

### Assertions

1. **Specific Assertions**: Test exact values, not just non-null
2. **Multiple Assertions**: Verify all aspects of the result
3. **Error Messages**: Clear failure messages for debugging
4. **Performance Bounds**: Set reasonable performance expectations

## Continuous Integration

### Automated Testing

```yaml
# Example CI configuration
test:
  script:
    - xcodebuild test -scheme CurrencyConverter -destination 'platform=iOS Simulator,name=iPhone 14'
  coverage: '/Code Coverage: (\d+\.?\d*)%/'
  artifacts:
    reports:
      junit: test-results.xml
    paths:
      - coverage/
```

### Test Metrics

- **Code Coverage**: Target 80%+ coverage for business logic
- **Test Performance**: Unit tests should complete in under 10 seconds
- **Reliability**: Tests should pass consistently (99%+ success rate)
- **Maintainability**: Tests should be easy to understand and modify

This comprehensive testing strategy ensures that the modular architecture is thoroughly tested at every level, from individual components to complete user workflows.