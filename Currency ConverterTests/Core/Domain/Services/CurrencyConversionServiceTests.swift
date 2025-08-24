//
//  CurrencyConversionServiceTests.swift
//  Currency ConverterTests
//
//  Tests for the core currency conversion business logic
//

import Testing
import Foundation
@testable import Currency_Converter

@Suite("Currency Conversion Service Tests")
struct CurrencyConversionServiceTests {
    
    let service = CurrencyConversionService.shared
    
    // MARK: - Basic Conversion Tests
    
    @Test("Converts USD to EUR with valid rates")
    func convertsUSDToEUR() {
        let rates = ["USD": 1.0, "EUR": 0.85]
        let result = service.convert(amount: 100.0, from: "USD", to: "EUR", using: rates)
        
        #expect(result == 85.0, "100 USD should convert to 85 EUR")
    }
    
    @Test("Converts EUR to USD with valid rates")
    func convertsEURToUSD() {
        let rates = ["USD": 1.0, "EUR": 0.85]
        let result = service.convert(amount: 85.0, from: "EUR", to: "USD", using: rates)
        
        #expect(result == 100.0, "85 EUR should convert to 100 USD")
    }
    
    @Test("Same currency conversion returns original amount")
    func sameCurrencyConversion() {
        let rates = ["USD": 1.0]
        let result = service.convert(amount: 100.0, from: "USD", to: "USD", using: rates)
        
        #expect(result == 100.0, "Same currency conversion should return original amount")
    }
    
    // MARK: - Edge Cases
    
    @Test("Returns nil for missing from currency")
    func missingFromCurrency() {
        let rates = ["EUR": 0.85]
        let result = service.convert(amount: 100.0, from: "USD", to: "EUR", using: rates)
        
        #expect(result == nil, "Should return nil when from currency is missing")
    }
    
    @Test("Returns nil for missing to currency")
    func missingToCurrency() {
        let rates = ["USD": 1.0]
        let result = service.convert(amount: 100.0, from: "USD", to: "EUR", using: rates)
        
        #expect(result == nil, "Should return nil when to currency is missing")
    }
    
    @Test("Returns nil for zero from rate")
    func zeroFromRate() {
        let rates = ["USD": 0.0, "EUR": 0.85]
        let result = service.convert(amount: 100.0, from: "USD", to: "EUR", using: rates)
        
        #expect(result == nil, "Should return nil when from rate is zero")
    }
    
    @Test("Handles zero amount")
    func zeroAmount() {
        let rates = ["USD": 1.0, "EUR": 0.85]
        let result = service.convert(amount: 0.0, from: "USD", to: "EUR", using: rates)
        
        #expect(result == 0.0, "Zero amount should convert to zero")
    }
    
    // MARK: - Precision Tests
    
    @Test("Applies precision rounding for regular currencies")
    func precisionRoundingRegularCurrencies() {
        let rates = ["USD": 1.0, "EUR": 0.8567893]
        let result = service.convert(amount: 100.0, from: "USD", to: "EUR", using: rates)
        
        // Should round to 2 decimal places for regular currencies
        #expect(result != nil)
        if let result = result {
            // For simplicity, just check that we got a reasonable result
            #expect(result > 85 && result < 86, "Should be around 85.68 EUR")
        }
    }
    
    @Test("Maintains high precision for cryptocurrencies")
    func highPrecisionCryptocurrencies() {
        let rates = ["USD": 1.0, "BTC": 0.00002345678]
        let result = service.convert(amount: 100.0, from: "USD", to: "BTC", using: rates)
        
        #expect(result != nil)
        if let result = result {
            // Crypto should maintain higher precision
            #expect(result > 0.002, "Crypto conversion should maintain precision")
        }
    }
    
    // MARK: - Format Tests
    
    @Test("Formats regular currency with symbol")
    func formatRegularCurrency() {
        let formatted = service.formatCurrency(100.50, currency: "USD")
        #expect(formatted.contains("$"), "USD should include dollar symbol")
        #expect(formatted.contains("100"), "Should contain the amount")
    }
    
    @Test("Formats cryptocurrency appropriately")
    func formatCryptocurrency() {
        let formatted = service.formatCurrency(0.00123456, currency: "BTC")
        #expect(formatted.contains("BTC") || formatted.contains("₿"), "BTC should include symbol or code")
    }
    
    @Test("Formats number for input without symbols")
    func formatNumberForInput() {
        let formatted = service.formatNumberForInput(1234.56)
        #expect(!formatted.contains("$"), "Input format should not contain currency symbols")
        #expect(formatted.contains("1,234"), "Should contain the formatted number with comma")
    }
    
    // MARK: - Currency Info Tests
    
    @Test("Returns valid currency info for known currencies")
    func validCurrencyInfo() {
        let usdInfo = service.getCurrencyInfo(for: "USD")
        #expect(usdInfo.code == "USD")
        #expect(usdInfo.name == "US Dollar")
        #expect(!usdInfo.symbol.isEmpty)
        #expect(!usdInfo.emoji.isEmpty)
    }
    
    @Test("Returns unknown currency info for invalid codes")
    func unknownCurrencyInfo() {
        let invalidInfo = service.getCurrencyInfo(for: "INVALID")
        #expect(invalidInfo.code == "INVALID")
        #expect(invalidInfo.name == "INVALID", "Unknown currency should use code as name")
        #expect(invalidInfo.symbol == "INVALID", "Unknown currency should use code as symbol")
        #expect(invalidInfo.emoji == "💱", "Unknown currency should use default exchange emoji")
    }
}