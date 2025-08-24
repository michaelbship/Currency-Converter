import Foundation

class CurrencyConverter {
    static let shared = CurrencyConverter()
    
    private init() {}
    
    func convert(
        amount: Decimal,
        from fromCurrency: String,
        to toCurrency: String,
        using rates: [String: Double]
    ) -> Decimal? {
        // Why validate rates: Ensure we have valid exchange rate data for both currencies
        guard let fromRate = rates[fromCurrency],
              let toRate = rates[toCurrency],
              fromRate > 0, toRate > 0 else {
            return nil
        }
        
        // Why two-step conversion: Exchange rate APIs typically provide rates relative
        // to a base currency (e.g., USD). To convert EUR->JPY, we convert:
        // EUR -> USD (divide by EUR rate) -> JPY (multiply by JPY rate)
        let baseAmount = amount / Decimal(fromRate)
        let convertedAmount = baseAmount * Decimal(toRate)
        
        return convertedAmount
    }
    
    func formatCurrency(_ amount: Decimal, currency: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currency
        formatter.maximumFractionDigits = getCurrencyDecimalPlaces(currency)
        formatter.minimumFractionDigits = 0
        
        // For very small amounts, show more decimal places
        if amount < 1 {
            formatter.maximumFractionDigits = 6
        } else if amount < 100 {
            formatter.maximumFractionDigits = 4
        }
        
        return formatter.string(from: amount as NSDecimalNumber) ?? "\(amount)"
    }
    
    func formatCurrencySmartly(_ amount: Decimal, currency: String) -> String {
        let currencyInfo = CurrencyInfo.currencyInfo(for: currency)
        
        // Format the number first
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        
        // Apply international notation setting if enabled
        let useInternationalNotation = UserDefaults.standard.bool(forKey: "use_international_notation")
        if useInternationalNotation {
            // International notation: comma as decimal separator, period/space as thousands separator
            formatter.groupingSeparator = "."
            formatter.decimalSeparator = ","
        } else {
            // American notation: period as decimal separator, comma as thousands separator
            formatter.groupingSeparator = ","
            formatter.decimalSeparator = "."
        }
        
        
        // Check if custom decimal places are enabled
        let enableCustomDecimalPlaces = UserDefaults.standard.bool(forKey: "enable_custom_decimal_places")
        let customDecimalPlaces = UserDefaults.standard.integer(forKey: "custom_decimal_places")
        
        if enableCustomDecimalPlaces {
            // Use the user's custom decimal places setting
            formatter.maximumFractionDigits = customDecimalPlaces
            formatter.minimumFractionDigits = customDecimalPlaces > 0 ? 0 : 0  // Still allow removing unnecessary zeroes
        } else {
            // Use the smart formatting logic
            if amount < 0.01 && amount > 0 {
                formatter.maximumFractionDigits = 6
                formatter.minimumFractionDigits = 0  // Don't force trailing zeroes
            } else if amount >= 1000000 {
                formatter.maximumFractionDigits = 0
                formatter.minimumFractionDigits = 0
            } else if amount >= 1000 {
                formatter.maximumFractionDigits = 2
                formatter.minimumFractionDigits = 0  // Allow $1000 instead of $1000.00
            } else if amount >= 1 {
                formatter.maximumFractionDigits = 2
                formatter.minimumFractionDigits = 0  // Allow $5 instead of $5.00
            } else {
                formatter.maximumFractionDigits = 4
                formatter.minimumFractionDigits = 0  // Don't force trailing zeroes
            }
            
            // Special case: for whole number amounts, don't show decimals unless needed
            let nsNumber = amount as NSDecimalNumber
            let doubleValue = nsNumber.doubleValue
            if doubleValue.truncatingRemainder(dividingBy: 1) == 0 && amount >= 1 && !enableCustomDecimalPlaces {
                formatter.maximumFractionDigits = 0
                formatter.minimumFractionDigits = 0
            }
        }
        
        let formattedNumber = formatter.string(from: amount as NSDecimalNumber) ?? "\(amount)"
        
        // Consistent formatting: symbol directly before number (no space)
        // This follows most common currency conventions (e.g., $100, €50, ¥1000)
        return "\(currencyInfo.symbol)\(formattedNumber)"
    }
    
    func formatNumberForDisplay(_ amount: Decimal) -> String {
        // Format numbers without currency symbols for compact display areas
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        
        // Apply international notation setting if enabled
        let useInternationalNotation = UserDefaults.standard.bool(forKey: "use_international_notation")
        if useInternationalNotation {
            // International notation: comma as decimal separator, period as thousands separator
            formatter.groupingSeparator = "."
            formatter.decimalSeparator = ","
        } else {
            // American notation: period as decimal separator, comma as thousands separator
            formatter.groupingSeparator = ","
            formatter.decimalSeparator = "."
        }
        
        // Check if custom decimal places are enabled
        let enableCustomDecimalPlaces = UserDefaults.standard.bool(forKey: "enable_custom_decimal_places")
        let customDecimalPlaces = UserDefaults.standard.integer(forKey: "custom_decimal_places")
        
        if enableCustomDecimalPlaces {
            // Use the user's custom decimal places setting
            formatter.maximumFractionDigits = customDecimalPlaces
            formatter.minimumFractionDigits = customDecimalPlaces > 0 ? 0 : 0  // Still allow removing unnecessary zeroes
        } else {
            // Use smart formatting logic for compact display
            if amount < 0.01 && amount > 0 {
                formatter.maximumFractionDigits = 6
                formatter.minimumFractionDigits = 0
            } else if amount >= 1000000 {
                formatter.maximumFractionDigits = 0
                formatter.minimumFractionDigits = 0
            } else if amount >= 1000 {
                formatter.maximumFractionDigits = 2
                formatter.minimumFractionDigits = 0
            } else if amount >= 1 {
                formatter.maximumFractionDigits = 2
                formatter.minimumFractionDigits = 0
            } else {
                formatter.maximumFractionDigits = 4
                formatter.minimumFractionDigits = 0
            }
            
            // Special case: for whole number amounts, don't show decimals unless needed
            let nsNumber = amount as NSDecimalNumber
            let doubleValue = nsNumber.doubleValue
            if doubleValue.truncatingRemainder(dividingBy: 1) == 0 && amount >= 1 && !enableCustomDecimalPlaces {
                formatter.maximumFractionDigits = 0
                formatter.minimumFractionDigits = 0
            }
        }
        
        return formatter.string(from: amount as NSDecimalNumber) ?? "\(amount)"
    }
    
    private func getCurrencyDecimalPlaces(_ currency: String) -> Int {
        switch currency {
        case "JPY", "KRW": // Currencies that don't use decimal places
            return 0
        case "BHD", "JOD", "KWD": // Currencies with 3 decimal places
            return 3
        default:
            return 2
        }
    }
}

extension Decimal {
    var doubleValue: Double {
        return NSDecimalNumber(decimal: self).doubleValue
    }
}