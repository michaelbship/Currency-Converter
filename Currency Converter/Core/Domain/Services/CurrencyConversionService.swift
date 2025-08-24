import Foundation

// MARK: - Currency Conversion Service

/// Concrete implementation of currency conversion business logic
/// Why separate service: Pure business logic isolated from data sources and UI
/// Enables easy testing and reuse across different interfaces
final class CurrencyConversionService: CurrencyConversionProtocol {
    
    // MARK: - Singleton
    
    /// Shared instance for app-wide use
    /// Why singleton: Stateless service that can be safely shared
    /// Reduces memory usage and ensures consistent formatting rules
    static let shared = CurrencyConversionService()
    
    // MARK: - Private Properties
    
    /// Number formatter for currency display
    /// Why lazy: Expensive to create, only initialize when needed
    private lazy var currencyFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.minimumFractionDigits = 0
        return formatter
    }()
    
    /// Number formatter for decimal display (no currency symbol)
    /// Why separate formatter: Different formatting needs for different contexts
    private lazy var decimalFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = ","
        formatter.decimalSeparator = "."
        formatter.minimumFractionDigits = 0
        return formatter
    }()
    
    // MARK: - Private Initialization
    
    /// Private initializer to enforce singleton pattern
    private init() {}
    
    // MARK: - CurrencyConversionProtocol Implementation
    
    func convert(
        amount: Decimal,
        from fromCurrency: String,
        to toCurrency: String,
        using rates: [String: Double]
    ) -> Decimal? {
        
        // Why validate inputs: Prevent invalid conversions that could crash or give wrong results
        guard amount >= 0 else { return nil }
        
        // For same currency, apply precision rounding
        guard fromCurrency != toCurrency else {
            return applyPrecisionRounding(amount, currency: fromCurrency)
        }
        
        // Why check rates exist: Ensure we have valid exchange rate data for both currencies
        guard let fromRate = rates[fromCurrency],
              let toRate = rates[toCurrency],
              fromRate > 0, toRate > 0 else {
            return nil
        }
        
        // Why two-step conversion: Exchange rate APIs typically provide rates relative
        // to a base currency (e.g., USD). To convert EUR->JPY, we convert:
        // EUR -> USD (divide by EUR rate) -> JPY (multiply by JPY rate)
        //
        // Mathematical explanation:
        // If 1 USD = 0.85 EUR and 1 USD = 110 JPY
        // To convert 100 EUR to JPY:
        // 1. Convert EUR to USD: 100 EUR ÷ 0.85 = 117.65 USD
        // 2. Convert USD to JPY: 117.65 USD × 110 = 12,941.18 JPY
        let baseAmount = amount / Decimal(fromRate)
        let convertedAmount = baseAmount * Decimal(toRate)
        
        // Apply precision rounding based on target currency
        return applyPrecisionRounding(convertedAmount, currency: toCurrency)
    }
    
    func formatCurrency(_ amount: Decimal, currency: String) -> String {
        // Configure formatter for specific currency
        currencyFormatter.currencyCode = currency
        currencyFormatter.maximumFractionDigits = getCurrencyDecimalPlaces(currency)
        
        // Why dynamic decimal places: Different currencies have different precision needs
        // Small amounts need more precision, large amounts need less
        if amount < 1 && amount > 0 {
            currencyFormatter.maximumFractionDigits = 6
        } else if amount < 100 {
            currencyFormatter.maximumFractionDigits = 4
        } else if amount >= 1000000 {
            currencyFormatter.maximumFractionDigits = 0
        }
        
        return currencyFormatter.string(from: amount as NSDecimalNumber) ?? "\(amount)"
    }
    
    func getCurrencyInfo(for currencyCode: String) -> CurrencyInfo {
        return CurrencyInfo.currencyInfo(for: currencyCode)
    }
    
    // MARK: - Additional Formatting Methods
    
    /// Format currency amount with smart precision (no currency symbol)
    /// Why separate method: Sometimes we need the number without currency symbol
    func formatCurrencySmartly(_ amount: Decimal, currency: String) -> String {
        let currencyInfo = CurrencyInfo.currencyInfo(for: currency)
        
        // Configure decimal formatter
        decimalFormatter.maximumFractionDigits = getCurrencyDecimalPlaces(currency)
        
        // Why dynamic precision: Provides appropriate detail level for different amounts
        if amount < 0.01 && amount > 0 {
            decimalFormatter.maximumFractionDigits = 6
            decimalFormatter.minimumFractionDigits = 6
        } else if amount >= 1000000 {
            decimalFormatter.maximumFractionDigits = 0
        } else if amount >= 1000 {
            decimalFormatter.maximumFractionDigits = 2
        } else if amount >= 1 {
            decimalFormatter.maximumFractionDigits = 2
        } else {
            decimalFormatter.maximumFractionDigits = 4
        }
        
        let formattedNumber = decimalFormatter.string(from: amount as NSDecimalNumber) ?? "\(amount)"
        
        // Why symbol prefix: Follows most common currency conventions (e.g., $100, €50, ¥1000)
        return "\(currencyInfo.symbol)\(formattedNumber)"
    }
    
    /// Format number for input fields (with commas, no currency symbol)
    /// Why separate method: Input fields need different formatting than display
    func formatNumberForInput(_ amount: Decimal) -> String {
        decimalFormatter.maximumFractionDigits = 2
        decimalFormatter.minimumFractionDigits = 0
        
        // Why limit decimals for input: Prevents overly precise input that's not meaningful
        if amount >= 1000000 {
            decimalFormatter.maximumFractionDigits = 0
        }
        
        return decimalFormatter.string(from: amount as NSDecimalNumber) ?? "\(amount)"
    }
    
    /// Calculate exchange rate between two currencies for display
    /// Why separate method: UI often needs to show "1 USD = 0.85 EUR" style rates
    func calculateExchangeRate(
        from fromCurrency: String,
        to toCurrency: String,
        using rates: [String: Double]
    ) -> Double? {
        guard let fromRate = rates[fromCurrency],
              let toRate = rates[toCurrency],
              fromRate > 0 else {
            return nil
        }
        
        return toRate / fromRate
    }
    
    /// Check if currency pair is supported
    /// Why validation: Prevents attempting conversions with unsupported currencies
    func isCurrencyPairSupported(
        from fromCurrency: String,
        to toCurrency: String,
        using rates: [String: Double]
    ) -> Bool {
        return rates[fromCurrency] != nil && rates[toCurrency] != nil
    }
    
    // MARK: - Private Helper Methods
    
    /// Get appropriate decimal places for a currency
    /// Why currency-specific: Different currencies have different decimal conventions
    func getCurrencyDecimalPlaces(_ currency: String) -> Int {
        switch currency {
        case "JPY", "KRW", "VND", "CLP", "PYG", "RWF", "UGX": 
            // Currencies that don't typically use decimal places
            return 0
        case "BHD", "JOD", "KWD", "OMR", "TND":
            // Currencies with 3 decimal places
            return 3
        case "CLF":
            // Chilean Unit of Account (UF) uses 4 decimal places
            return 4
        default:
            // Most currencies use 2 decimal places
            return 2
        }
    }
    
    /// Apply precision rounding based on currency type
    /// Why precision control: Prevents displaying meaningless decimal places and storage bloat
    private func applyPrecisionRounding(_ amount: Decimal, currency: String) -> Decimal {
        // Check if this is a special currency that needs higher precision
        if isHighPrecisionCurrency(currency) {
            // For crypto and commodities, keep higher precision (up to 8 decimal places)
            let roundedAmount = NSDecimalNumber(decimal: amount)
            let rounded = roundedAmount.rounding(accordingToBehavior: NSDecimalNumberHandler(
                roundingMode: .bankers,
                scale: 8,
                raiseOnExactness: false,
                raiseOnOverflow: false,
                raiseOnUnderflow: false,
                raiseOnDivideByZero: false
            ))
            return rounded.decimalValue
        } else {
            // For regular currencies, enforce backend precision limit
            let maxDecimalPlaces = min(getCurrencyDecimalPlaces(currency), 2) // Never more than 2 for regular currencies
            
            let roundedAmount = NSDecimalNumber(decimal: amount)
            let rounded = roundedAmount.rounding(accordingToBehavior: NSDecimalNumberHandler(
                roundingMode: .bankers,
                scale: Int16(maxDecimalPlaces),
                raiseOnExactness: false,
                raiseOnOverflow: false,
                raiseOnUnderflow: false,
                raiseOnDivideByZero: false
            ))
            return rounded.decimalValue
        }
    }
    
    /// Check if currency requires high precision (crypto, commodities, etc.)
    /// Why special handling: Some currencies/commodities need more decimal places due to value ranges
    private func isHighPrecisionCurrency(_ currency: String) -> Bool {
        let highPrecisionCurrencies: Set<String> = [
            // Cryptocurrencies
            "BTC", "ETH", "LTC", "XRP", "ADA", "DOT", "SOL", "MATIC", "AVAX", "LINK",
            "UNI", "ATOM", "XLM", "VET", "ALGO", "XTZ", "FIL", "TRX", "EOS", "AAVE",
            "MKR", "COMP", "YFI", "CRV", "SNX", "SUSHI", "1INCH", "ENJ", "BAT", "ZRX",
            
            // Precious metals and commodities
            "XAU", "XAG", "XPT", "XPD", // Gold, Silver, Platinum, Palladium
            "OIL", "BRENT", "WTI", // Oil
            "GAS", "NGAS", // Natural Gas
            
            // Micro currencies or very small denomination currencies
            "DOGE", "SHIB", "PEPE" // Meme coins with very small values
        ]
        
        return highPrecisionCurrencies.contains(currency)
    }
}

// MARK: - Currency Validation Service

/// Service for validating currency codes and amounts
/// Why separate service: Validation logic can be complex and should be testable
final class CurrencyValidationService {
    
    // MARK: - Singleton
    
    static let shared = CurrencyValidationService()
    
    private init() {}
    
    // MARK: - Validation Methods
    
    /// Validate that currency code is supported
    /// Why validation: Prevents runtime errors with unsupported currencies
    func isValidCurrencyCode(_ code: String) -> Bool {
        return CurrencyInfo.supportedCurrencies.contains { $0.code == code }
    }
    
    /// Validate amount for currency conversion
    /// Why validation: Ensures amounts are within reasonable ranges
    func isValidAmount(_ amount: Decimal) -> Bool {
        // Why these limits: Prevent overflow and underflow in calculations
        return amount >= 0 && amount <= Decimal(999_999_999_999.99)
    }
    
    /// Validate amount string input
    /// Why string validation: User input needs to be validated before parsing
    func isValidAmountString(_ amountString: String) -> Bool {
        // Remove commas for validation
        let cleanString = amountString.replacingOccurrences(of: ",", with: "")
        
        // Check if it's a valid decimal number
        guard let _ = Decimal(string: cleanString) else {
            return false
        }
        
        // Check format (allow digits, decimal point, commas)
        let allowedCharacters = CharacterSet(charactersIn: "0123456789.,")
        return cleanString.unicodeScalars.allSatisfy { allowedCharacters.contains($0) }
    }
    
    /// Get maximum allowed decimal places for currency input
    /// Why limits: Prevents overly precise input that's not meaningful
    func getMaxDecimalPlaces(for currency: String) -> Int {
        let service = CurrencyConversionService.shared
        return service.getCurrencyDecimalPlaces(currency)
    }
}

// MARK: - Currency Comparison Service

/// Service for comparing and ranking currencies
/// Why separate service: Complex comparison logic should be isolated and testable
final class CurrencyComparisonService {
    
    // MARK: - Singleton
    
    static let shared = CurrencyComparisonService()
    
    private init() {}
    
    // MARK: - Comparison Methods
    
    /// Compare two currency amounts in the same currency
    /// Why method: Decimal comparison can be tricky with floating point precision
    func compareAmounts(_ amount1: Decimal, _ amount2: Decimal) -> ComparisonResult {
        if amount1 < amount2 {
            return .orderedAscending
        } else if amount1 > amount2 {
            return .orderedDescending
        } else {
            return .orderedSame
        }
    }
    
    /// Get currency strength ranking based on USD rates
    /// Why ranking: Useful for displaying currencies in order of strength
    func getCurrencyStrengthRanking(using rates: [String: Double]) -> [String] {
        return rates
            .filter { $0.value > 0 }
            .sorted { $0.value > $1.value }
            .map { $0.key }
    }
    
    /// Check if one currency is significantly stronger than another
    /// Why significance check: Helps identify meaningful differences vs. minor fluctuations
    func isSignificantlyStronger(
        _ currency1: String,
        than currency2: String,
        using rates: [String: Double],
        threshold: Double = 0.1
    ) -> Bool {
        guard let rate1 = rates[currency1],
              let rate2 = rates[currency2],
              rate1 > 0, rate2 > 0 else {
            return false
        }
        
        let difference = abs(rate1 - rate2) / max(rate1, rate2)
        return difference >= threshold
    }
}