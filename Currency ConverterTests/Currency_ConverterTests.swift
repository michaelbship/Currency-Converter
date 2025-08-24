//
//  Currency_ConverterTests.swift
//  Currency ConverterTests
//
//  Test Suite Entry Point
//  This file serves as the main test coordinator and contains integration tests
//

import Testing
@testable import Currency_Converter

// MARK: - Integration Tests

@Suite("Currency Converter Integration Tests")
struct CurrencyConverterIntegrationTests {

    @Test("App launches successfully")
    func appLaunchesSuccessfully() async throws {
        // Test that the app can initialize without crashing
        let container = DependencyContainer(testMode: true)
        let errors = container.validateDependencies()
        #expect(errors.isEmpty, "Dependency validation should pass: \(errors)")
    }
    
    @Test("End-to-end currency conversion flow")
    func endToEndConversionFlow() async throws {
        // Test complete conversion flow from input to result
        let container = DependencyContainer(testMode: true)
        let useCase = container.getCurrencyConversionUseCase()
        
        // Simulate exchange rate data
        await useCase.fetchExchangeRates(baseCurrency: "USD")
        
        let result = useCase.convertCurrency(
            amount: 100.0,
            from: "USD",
            to: "EUR"
        )
        
        switch result {
        case .success(let data):
            #expect(data.originalAmount == 100.0)
            #expect(data.fromCurrency == "USD")
            #expect(data.toCurrency == "EUR")
            #expect(data.convertedAmount > 0)
        case .failure(let error):
            Issue.record("Conversion should succeed, got: \(error)")
        }
    }
}

// MARK: - Smoke Tests

@Suite("Smoke Tests")
struct SmokeTests {
    
    @Test("All services can be instantiated")
    func allServicesInstantiate() {
        let container = DependencyContainer(testMode: true)
        
        // Test that all services can be created without throwing
        _ = container.getConfiguration()
        _ = container.getNetworkProvider()
        _ = container.getCacheProvider()
        _ = container.getCurrencyConversionService()
        _ = container.getExchangeRateRepository()
        _ = container.getCurrencyConversionUseCase()
        _ = container.getAnalyticsProvider()
    }
    
    @Test("Currency info is available for major currencies")
    func majorCurrenciesAvailable() {
        let majorCurrencies = ["USD", "EUR", "GBP", "JPY", "CAD", "AUD"]
        
        for currency in majorCurrencies {
            let info = CurrencyInfo.currencyInfo(for: currency)
            #expect(!info.name.isEmpty, "Currency \(currency) should have a name")
            #expect(!info.emoji.isEmpty, "Currency \(currency) should have an emoji")
        }
    }
}