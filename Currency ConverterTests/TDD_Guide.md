# Test-Driven Development (TDD) Guide for Currency Converter

## Overview

This guide establishes our Test-Driven Development workflow for the Currency Converter app. We use Swift Testing (the modern testing framework) rather than XCTest.

## TDD Cycle: Red → Green → Refactor

### 1. Red: Write a Failing Test

First, write a test that describes the desired behavior. The test should fail initially because the feature doesn't exist yet.

```swift
@Test("Converts USD to EUR with correct rate")
func convertUSDToEUR() {
    let service = CurrencyConversionService()
    let result = service.convert(amount: 100, from: "USD", to: "EUR", using: ["USD": 1.0, "EUR": 0.85])
    
    #expect(result == 85.0, "100 USD should convert to 85 EUR")
}
```

### 2. Green: Write Minimal Code to Pass

Implement just enough code to make the test pass. Don't worry about perfection yet.

```swift
func convert(amount: Decimal, from: String, to: String, using rates: [String: Double]) -> Decimal? {
    // Minimal implementation
    if from == "USD" && to == "EUR" {
        return amount * 0.85
    }
    return nil
}
```

### 3. Refactor: Improve the Code

Now improve the code while keeping all tests passing.

```swift
func convert(amount: Decimal, from: String, to: String, using rates: [String: Double]) -> Decimal? {
    guard let fromRate = rates[from],
          let toRate = rates[to],
          fromRate > 0 else {
        return nil
    }
    
    return amount * Decimal(toRate / fromRate)
}
```

## Test Structure

### Test Organization

- **Unit Tests**: Test individual components in isolation
- **Integration Tests**: Test component interactions
- **UI Tests**: Test user interactions (separate target)

### Test File Naming Convention

```
ComponentNameTests.swift
```

Examples:
- `CurrencyConversionServiceTests.swift`
- `CurrencyConverterViewModelTests.swift`
- `DependencyContainerTests.swift`

### Test Method Naming Convention

Use descriptive names that explain what is being tested:

```swift
@Test("Should convert USD to EUR with valid rates")
func shouldConvertUSDToEURWithValidRates() { }

@Test("Should return nil when from currency is missing")
func shouldReturnNilWhenFromCurrencyIsMissing() { }

@Test("Should handle zero amount correctly")
func shouldHandleZeroAmountCorrectly() { }
```

## Mock Objects and Test Doubles

### When to Use Mocks

- External dependencies (network, database)
- Complex dependencies that are hard to set up
- When you want to verify specific interactions

### Mock Example

```swift
class MockExchangeRateProvider: ExchangeRateProviderProtocol {
    var shouldFailFetch = false
    var fetchCallCount = 0
    
    func fetchExchangeRates(baseCurrency: String, forceRefresh: Bool) async throws -> ExchangeRateData {
        fetchCallCount += 1
        
        if shouldFailFetch {
            throw MockError.fetchFailed
        }
        
        return ExchangeRateData(
            base: baseCurrency,
            date: "2024-01-01",
            rates: ["USD": 1.0, "EUR": 0.85],
            timestamp: Date()
        )
    }
}
```

## Test Suites Organization

### Core Domain Tests
```
Core/
  Domain/
    Services/
      CurrencyConversionServiceTests.swift
    UseCases/
      CurrencyConversionUseCaseTests.swift
  DependencyInjection/
    DependencyContainerTests.swift
  Logging/
    AnyCodableTests.swift
    JSONLogHandlerTests.swift
```

### ViewModels Tests
```
ViewModels/
  CurrencyConverterViewModelTests.swift
```

### Models Tests
```
Models/
  ExchangeRateModelsTests.swift
```

## Testing Best Practices

### 1. Test Naming with Swift Testing

Use the `@Test` attribute with descriptive names:

```swift
@Test("Feature description with specific scenario")
func testMethodName() {
    // Test implementation
}
```

### 2. Use Descriptive Assertions

```swift
// Good
#expect(result == 85.0, "100 USD should convert to 85 EUR with rate 0.85")

// Less good
#expect(result == 85.0)
```

### 3. Test Edge Cases

Always test:
- Null/nil values
- Empty collections
- Boundary conditions
- Error conditions

### 4. Keep Tests Independent

Each test should be able to run in isolation:

```swift
@Suite("Currency Conversion Tests")
struct CurrencyConversionTests {
    
    @Test("First test")
    func firstTest() {
        // Should not depend on other tests
    }
    
    @Test("Second test") 
    func secondTest() {
        // Should not depend on first test
    }
}
```

### 5. Use Test Suites for Organization

```swift
@Suite("Currency Conversion Service Tests")
struct CurrencyConversionServiceTests {
    
    @Suite("Basic Conversion Tests")
    struct BasicConversionTests {
        // Basic conversion tests
    }
    
    @Suite("Error Handling Tests")
    struct ErrorHandlingTests {
        // Error handling tests
    }
}
```

## TDD Workflow for New Features

### Example: Adding a New Currency Format Feature

#### Step 1: Write the Test (Red)

```swift
@Test("Should format Bitcoin with proper precision")
func shouldFormatBitcoinWithProperPrecision() {
    let service = CurrencyConversionService()
    let formatted = service.formatCurrency(0.00123456, currency: "BTC")
    
    #expect(formatted == "₿0.00123456", "Bitcoin should show 8 decimal places")
}
```

#### Step 2: Run Test (Should Fail)

```bash
swift test
```

The test should fail because the feature doesn't exist.

#### Step 3: Implement Minimal Code (Green)

```swift
func formatCurrency(_ amount: Decimal, currency: String) -> String {
    if currency == "BTC" {
        return "₿\(amount)"
    }
    return "\(amount)"
}
```

#### Step 4: Run Test (Should Pass)

```bash
swift test
```

#### Step 5: Refactor

Improve the implementation:

```swift
func formatCurrency(_ amount: Decimal, currency: String) -> String {
    let info = getCurrencyInfo(for: currency)
    
    if isHighPrecisionCurrency(currency) {
        let formatter = NumberFormatter()
        formatter.minimumFractionDigits = 8
        formatter.maximumFractionDigits = 8
        return "\(info.symbol)\(formatter.string(from: amount as NSDecimalNumber) ?? "\(amount)")"
    }
    
    // Regular currency formatting
    return "\(info.symbol)\(amount)"
}
```

#### Step 6: Add More Tests

```swift
@Test("Should format regular currency with 2 decimal places")
func shouldFormatRegularCurrencyWithTwoDecimalPlaces() {
    let service = CurrencyConversionService()
    let formatted = service.formatCurrency(123.456, currency: "USD")
    
    #expect(formatted == "$123.46", "Regular currencies should round to 2 decimal places")
}
```

## Running Tests

### Command Line

```bash
# Run all tests
swift test

# Run specific test suite
swift test --filter CurrencyConversionServiceTests

# Run with verbose output
swift test --verbose
```

### Xcode

1. Press `Cmd+U` to run all tests
2. Use the Test Navigator to run specific tests
3. View test results in the Report Navigator

## Continuous Integration

### GitHub Actions Example

```yaml
name: Tests
on: [push, pull_request]

jobs:
  test:
    runs-on: macOS-latest
    steps:
    - uses: actions/checkout@v3
    - name: Run tests
      run: swift test
```

## Test Coverage

### Measuring Coverage

```bash
swift test --enable-code-coverage
```

### Coverage Goals

- **Unit Tests**: Aim for 80%+ coverage
- **Critical Paths**: 100% coverage for conversion logic
- **Edge Cases**: All error conditions covered

## Common Patterns

### Testing Async Code

```swift
@Test("Should fetch exchange rates successfully")
func shouldFetchExchangeRatesSuccessfully() async throws {
    let useCase = CurrencyConversionUseCase(/* dependencies */)
    
    await useCase.fetchExchangeRates(baseCurrency: "USD")
    
    #expect(useCase.currentExchangeData != nil)
}
```

### Testing Published Properties

```swift
@Test("Should update loading state")
func shouldUpdateLoadingState() async {
    let viewModel = CurrencyConverterViewModel()
    
    // Setup expectation for published property
    var loadingStates: [Bool] = []
    let cancellable = viewModel.$isLoading.sink { loadingStates.append($0) }
    
    viewModel.refreshRates()
    
    // Wait and verify state changes
    try! await Task.sleep(for: .milliseconds(100))
    #expect(loadingStates.contains(true), "Should set loading to true")
    
    cancellable.cancel()
}
```

### Testing Error Conditions

```swift
@Test("Should handle network error gracefully")
func shouldHandleNetworkErrorGracefully() async {
    let mockProvider = MockExchangeRateProvider()
    mockProvider.shouldFailFetch = true
    
    let useCase = CurrencyConversionUseCase(exchangeRateProvider: mockProvider, /* other deps */)
    
    await useCase.fetchExchangeRates(baseCurrency: "USD")
    
    #expect(useCase.errorMessage != nil, "Should set error message")
    #expect(useCase.currentExchangeData == nil, "Should not have data on error")
}
```

## Test Data Management

### Creating Test Data

```swift
extension ExchangeRateData {
    static func mock(base: String = "USD") -> ExchangeRateData {
        return ExchangeRateData(
            base: base,
            date: "2024-01-01",
            rates: [
                "USD": 1.0,
                "EUR": 0.85,
                "GBP": 0.73,
                "JPY": 110.0
            ],
            timestamp: Date()
        )
    }
}
```

### Test Database

For Core Data tests, use an in-memory store:

```swift
class TestPersistenceController {
    static func inMemory() -> PersistenceController {
        let controller = PersistenceController(inMemory: true)
        return controller
    }
}
```

## Next Steps

1. **Write tests before implementing new features**
2. **Maintain high test coverage**
3. **Run tests frequently during development**
4. **Refactor tests along with production code**
5. **Add integration tests for complex workflows**

Remember: Good tests are your safety net for refactoring and adding new features confidently!