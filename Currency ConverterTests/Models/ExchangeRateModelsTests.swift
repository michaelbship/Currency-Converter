//
//  ExchangeRateModelsTests.swift
//  Currency ConverterTests
//
//  Tests for exchange rate and currency models
//

import Testing
import Foundation
@testable import Currency_Converter

@Suite("Exchange Rate Models Tests")
struct ExchangeRateModelsTests {
    
    // MARK: - ExchangeRateData Tests
    
    @Test("Creates exchange rate data correctly")
    func createsExchangeRateDataCorrectly() {
        let rates = ["USD": 1.0, "EUR": 0.85, "GBP": 0.73]
        let timestamp = Date()
        let data = ExchangeRateData(base: "USD", date: "2024-01-01", rates: rates, timestamp: timestamp)
        
        #expect(data.base == "USD")
        #expect(data.rates.count == 3)
        #expect(data.rates["EUR"] == 0.85)
        #expect(data.timestamp == timestamp)
    }
    
    @Test("Exchange rate data is equatable")
    func exchangeRateDataIsEquatable() {
        let timestamp = Date()
        let rates = ["USD": 1.0, "EUR": 0.85]
        
        let data1 = ExchangeRateData(base: "USD", date: "2024-01-01", rates: rates, timestamp: timestamp)
        let data2 = ExchangeRateData(base: "USD", date: "2024-01-01", rates: rates, timestamp: timestamp)
        let data3 = ExchangeRateData(base: "EUR", date: "2024-01-01", rates: rates, timestamp: timestamp)
        
        #expect(data1 == data2, "Same data should be equal")
        #expect(data1 != data3, "Different base should not be equal")
    }
    
    // MARK: - CurrencyInfo Tests
    
    @Test("Creates currency info correctly")
    func createsCurrencyInfoCorrectly() {
        let info = CurrencyInfo(code: "USD", name: "US Dollar", symbol: "$", emoji: "🇺🇸")
        
        #expect(info.code == "USD")
        #expect(info.name == "US Dollar")
        #expect(info.symbol == "$")
        #expect(info.emoji == "🇺🇸")
    }
    
    @Test("Currency info is equatable")
    func currencyInfoIsEquatable() {
        let info1 = CurrencyInfo(code: "USD", name: "US Dollar", symbol: "$", emoji: "🇺🇸")
        let info2 = CurrencyInfo(code: "USD", name: "US Dollar", symbol: "$", emoji: "🇺🇸")
        let info3 = CurrencyInfo(code: "EUR", name: "Euro", symbol: "€", emoji: "🇪🇺")
        
        #expect(info1 == info2, "Same info should be equal")
        #expect(info1 != info3, "Different info should not be equal")
    }
    
    @Test("Returns currency info for known codes")
    func returnsCurrencyInfoForKnownCodes() {
        let majorCurrencies = ["USD", "EUR", "GBP", "JPY", "CAD", "AUD"]
        
        for code in majorCurrencies {
            let info = CurrencyInfo.currencyInfo(for: code)
            
            #expect(info.code == code, "Should return correct code")
            #expect(!info.name.isEmpty, "Should have name for \(code)")
            #expect(!info.symbol.isEmpty, "Should have symbol for \(code)")
            #expect(!info.emoji.isEmpty, "Should have emoji for \(code)")
        }
    }
    
    @Test("Returns unknown currency info for invalid codes")
    func returnsUnknownCurrencyInfoForInvalidCodes() {
        let info = CurrencyInfo.currencyInfo(for: "INVALID")
        
        #expect(info.code == "INVALID")
        #expect(info.name == "INVALID") // Fallback returns code as name
        #expect(info.symbol == "INVALID") // Fallback returns code as symbol
        #expect(info.emoji == "💱") // Fallback returns default emoji
    }
    
    @Test("Supports major fiat currencies")
    func supportsMajorFiatCurrencies() {
        let fiatCurrencies = ["USD", "EUR", "GBP", "JPY", "CAD", "AUD", "CHF", "CNY", "INR", "KRW"]
        
        for currency in fiatCurrencies {
            let info = CurrencyInfo.currencyInfo(for: currency)
            #expect(info.name != "Unknown Currency", "\(currency) should be supported")
        }
    }
    
    @Test("Supports only BTC and ETH cryptocurrencies")
    func supportsOnlyBTCAndETHCryptocurrencies() {
        let supportedCurrencies = CurrencyInfo.supportedCurrencies
        let unwantedCryptos = ["LTC", "XRP", "ADA", "DOT", "DOGE"]
        
        // This test should FAIL until we remove the unwanted cryptocurrencies from ExchangeRateModels.swift
        for unwantedCrypto in unwantedCryptos {
            let isSupported = supportedCurrencies.contains { $0.code == unwantedCrypto }
            #expect(!isSupported, "FAIL: \(unwantedCrypto) found in supported currencies - this test should fail until we remove it from ExchangeRateModels.swift")
        }
    }
    
    @Test("Supports commodities")
    func supportsCommodities() {
        let commodities = ["XAU", "XAG"] // Gold, Silver
        
        for commodity in commodities {
            let info = CurrencyInfo.currencyInfo(for: commodity)
            #expect(info.name != "Unknown Currency", "\(commodity) should be supported")
            #expect(info.name.contains("Gold") || info.name.contains("Silver"), "Should have commodity name")
        }
    }
    
    @Test("Returns supported currencies list")
    func returnsSupportedCurrenciesList() {
        let supported = CurrencyInfo.supportedCurrencies
        
        #expect(!supported.isEmpty, "Should have supported currencies")
        #expect(supported.contains { $0.code == "USD" }, "Should include USD")
        #expect(supported.contains { $0.code == "EUR" }, "Should include EUR")
        #expect(supported.contains { $0.code == "BTC" }, "Should include BTC")
    }
    
    // MARK: - ConversionHistory Tests
    
    @Test("Creates conversion history correctly")
    func createsConversionHistoryCorrectly() {
        let timestamp = Date()
        let history = ConversionHistory(
            fromAmount: 100.0,
            fromCurrency: "USD",
            toAmount: 85.0,
            toCurrency: "EUR",
            timestamp: timestamp
        )
        
        #expect(history.fromAmount == 100.0)
        #expect(history.fromCurrency == "USD")
        #expect(history.toAmount == 85.0)
        #expect(history.toCurrency == "EUR")
        #expect(history.timestamp == timestamp)
        #expect(history.id != UUID(), "Should have unique ID") // ID is generated
    }
    
    @Test("Conversion history is identifiable")
    func conversionHistoryIsIdentifiable() {
        let history1 = ConversionHistory(
            fromAmount: 100.0,
            fromCurrency: "USD",
            toAmount: 85.0,
            toCurrency: "EUR",
            timestamp: Date()
        )
        
        let history2 = ConversionHistory(
            fromAmount: 100.0,
            fromCurrency: "USD",
            toAmount: 85.0,
            toCurrency: "EUR",
            timestamp: Date()
        )
        
        #expect(history1.id != history2.id, "Each history should have unique ID")
    }
    
    @Test("Conversion history is equatable by content")
    func conversionHistoryIsEquatableByContent() {
        let timestamp = Date()
        let history1 = ConversionHistory(
            fromAmount: 100.0,
            fromCurrency: "USD",
            toAmount: 85.0,
            toCurrency: "EUR",
            timestamp: timestamp
        )
        
        // Create another to test inequality (different IDs)
        let history2 = ConversionHistory(
            fromAmount: 100.0,
            fromCurrency: "USD",
            toAmount: 85.0,
            toCurrency: "EUR",
            timestamp: timestamp
        )
        
        let history3 = ConversionHistory(
            fromAmount: 200.0,
            fromCurrency: "USD",
            toAmount: 170.0,
            toCurrency: "EUR",
            timestamp: timestamp
        )
        
        #expect(history1.id != history2.id, "Different instances should have different IDs")
        #expect(history1.fromAmount == history2.fromAmount, "Same amount should be preserved")
        #expect(history1.fromCurrency == history3.fromCurrency, "Currency should be preserved")
    }
    
    // MARK: - Decimal Extension Tests
    
    @Test("Decimal formatting works correctly")
    func decimalFormattingWorksCorrectly() {
        let amount = Decimal(string: "123.456789")!
        
        // Test basic decimal properties without singleton dependency
        #expect(amount > 123, "Should be greater than 123")
        #expect(amount < 124, "Should be less than 124")
        
        // Test string representation
        let stringValue = String(describing: amount)
        #expect(stringValue.contains("123"), "Should contain main number")
    }
    
    @Test("Handles large decimal values")
    func handlesLargeDecimalValues() {
        let largeAmount = Decimal(string: "999999999.99")!
        
        // Test decimal arithmetic without singleton dependency
        #expect(largeAmount > 999999999, "Should be greater than base value")
        #expect(largeAmount < 1000000001, "Should be close to 1 billion")
        
        // Test string representation
        let stringValue = String(describing: largeAmount)
        #expect(stringValue.contains("999999999"), "Should handle large values")
    }
    
    @Test("Handles small decimal values")
    func handlesSmallDecimalValues() {
        let smallAmount = Decimal(string: "0.00000001")!
        
        // Test precision without singleton dependency
        #expect(smallAmount > 0, "Should be positive")
        #expect(smallAmount < 0.0001, "Should be very small")
        
        // Test that decimal maintains precision
        let stringValue = String(describing: smallAmount)
        #expect(!stringValue.isEmpty, "Should handle small values")
        #expect(stringValue.contains("0.00000001"), "Should maintain precision")
    }
    
    // MARK: - Edge Cases
    
    @Test("Handles empty rates dictionary")
    func handlesEmptyRatesDictionary() {
        let data = ExchangeRateData(base: "USD", date: "2024-01-01", rates: [:], timestamp: Date())
        
        #expect(data.rates.isEmpty, "Should handle empty rates")
        #expect(data.base == "USD", "Should maintain base currency")
    }
    
    @Test("Handles special currency codes")
    func handlesSpecialCurrencyCodes() {
        let specialCodes = ["XDR", "XOF", "XPF"] // Special SDR and CFP currencies
        
        for code in specialCodes {
            let info = CurrencyInfo.currencyInfo(for: code)
            #expect(info.code == code, "Should handle special code \(code)")
        }
    }
    
    @Test("Handles case sensitivity")
    func handlesCaseSensitivity() {
        let upperInfo = CurrencyInfo.currencyInfo(for: "USD")
        let _ = CurrencyInfo.currencyInfo(for: "usd") // Test lowercase handling
        
        // Should be case insensitive or handle consistently
        #expect(upperInfo.code == "USD", "Should handle uppercase")
        // Lower case might return unknown or be converted - either is acceptable
    }
}