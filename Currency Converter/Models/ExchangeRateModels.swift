import Foundation

struct ExchangeRateResponse: Codable {
    let baseCode: String
    let timeLastUpdateUTC: String?
    let timeLastUpdateUnix: Double
    let rates: [String: Double]
    
    enum CodingKeys: String, CodingKey {
        case baseCode = "base_code"
        case timeLastUpdateUTC = "time_last_update_utc"
        case timeLastUpdateUnix = "time_last_update_unix"
        case rates
    }
}

// ExchangeRateData and CurrencyInfo moved to Core/Protocols/ExchangeRateProviderProtocol.swift
// to avoid circular imports with protocols

extension CurrencyInfo {
    static let supportedCurrencies: [CurrencyInfo] = [
        // Major Fiat Currencies
        CurrencyInfo(code: "USD", name: "US Dollar", symbol: "$", emoji: "🇺🇸"),
        CurrencyInfo(code: "EUR", name: "Euro", symbol: "€", emoji: "🇪🇺"),
        CurrencyInfo(code: "GBP", name: "British Pound", symbol: "£", emoji: "🇬🇧"),
        CurrencyInfo(code: "JPY", name: "Japanese Yen", symbol: "¥", emoji: "🇯🇵"),
        CurrencyInfo(code: "CAD", name: "Canadian Dollar", symbol: "C$", emoji: "🇨🇦"),
        CurrencyInfo(code: "AUD", name: "Australian Dollar", symbol: "A$", emoji: "🇦🇺"),
        CurrencyInfo(code: "CHF", name: "Swiss Franc", symbol: "CHF", emoji: "🇨🇭"),
        CurrencyInfo(code: "CNY", name: "Chinese Yuan", symbol: "¥", emoji: "🇨🇳"),
        CurrencyInfo(code: "INR", name: "Indian Rupee", symbol: "₹", emoji: "🇮🇳"),
        CurrencyInfo(code: "BRL", name: "Brazilian Real", symbol: "R$", emoji: "🇧🇷"),
        CurrencyInfo(code: "RUB", name: "Russian Ruble", symbol: "₽", emoji: "🇷🇺"),
        CurrencyInfo(code: "KRW", name: "South Korean Won", symbol: "₩", emoji: "🇰🇷"),
        CurrencyInfo(code: "MXN", name: "Mexican Peso", symbol: "$", emoji: "🇲🇽"),
        CurrencyInfo(code: "ARS", name: "Argentine Peso", symbol: "$", emoji: "🇦🇷"),
        CurrencyInfo(code: "SGD", name: "Singapore Dollar", symbol: "S$", emoji: "🇸🇬"),
        CurrencyInfo(code: "HKD", name: "Hong Kong Dollar", symbol: "HK$", emoji: "🇭🇰"),
        CurrencyInfo(code: "SEK", name: "Swedish Krona", symbol: "kr", emoji: "🇸🇪"),
        CurrencyInfo(code: "NOK", name: "Norwegian Krone", symbol: "kr", emoji: "🇳🇴"),
        CurrencyInfo(code: "ZAR", name: "South African Rand", symbol: "R", emoji: "🇿🇦"),
        
        // Additional Major Currencies
        CurrencyInfo(code: "COP", name: "Colombian Peso", symbol: "$", emoji: "🇨🇴"),
        CurrencyInfo(code: "TRY", name: "Turkish Lira", symbol: "₺", emoji: "🇹🇷"),
        CurrencyInfo(code: "NZD", name: "New Zealand Dollar", symbol: "NZ$", emoji: "🇳🇿"),
        CurrencyInfo(code: "DKK", name: "Danish Krone", symbol: "kr", emoji: "🇩🇰"),
        CurrencyInfo(code: "PLN", name: "Polish Złoty", symbol: "zł", emoji: "🇵🇱"),
        CurrencyInfo(code: "CZK", name: "Czech Koruna", symbol: "Kč", emoji: "🇨🇿"),
        CurrencyInfo(code: "HUF", name: "Hungarian Forint", symbol: "Ft", emoji: "🇭🇺"),
        CurrencyInfo(code: "RON", name: "Romanian Leu", symbol: "lei", emoji: "🇷🇴"),
        CurrencyInfo(code: "BGN", name: "Bulgarian Lev", symbol: "лв", emoji: "🇧🇬"),
        CurrencyInfo(code: "HRK", name: "Croatian Kuna", symbol: "kn", emoji: "🇭🇷"),
        CurrencyInfo(code: "ILS", name: "Israeli Shekel", symbol: "₪", emoji: "🇮🇱"),
        CurrencyInfo(code: "AED", name: "UAE Dirham", symbol: "د.إ", emoji: "🇦🇪"),
        CurrencyInfo(code: "SAR", name: "Saudi Riyal", symbol: "﷼", emoji: "🇸🇦"),
        CurrencyInfo(code: "THB", name: "Thai Baht", symbol: "฿", emoji: "🇹🇭"),
        CurrencyInfo(code: "MYR", name: "Malaysian Ringgit", symbol: "RM", emoji: "🇲🇾"),
        CurrencyInfo(code: "IDR", name: "Indonesian Rupiah", symbol: "Rp", emoji: "🇮🇩"),
        CurrencyInfo(code: "PHP", name: "Philippine Peso", symbol: "₱", emoji: "🇵🇭"),
        CurrencyInfo(code: "VND", name: "Vietnamese Dong", symbol: "₫", emoji: "🇻🇳"),
        CurrencyInfo(code: "ISK", name: "Icelandic Króna", symbol: "kr", emoji: "🇮🇸"),
        CurrencyInfo(code: "EGP", name: "Egyptian Pound", symbol: "£", emoji: "🇪🇬"),
        CurrencyInfo(code: "MAD", name: "Moroccan Dirham", symbol: "DH", emoji: "🇲🇦"),
        CurrencyInfo(code: "TND", name: "Tunisian Dinar", symbol: "د.ت", emoji: "🇹🇳"),
        CurrencyInfo(code: "KES", name: "Kenyan Shilling", symbol: "KSh", emoji: "🇰🇪"),
        CurrencyInfo(code: "UGX", name: "Ugandan Shilling", symbol: "USh", emoji: "🇺🇬"),
        CurrencyInfo(code: "GHS", name: "Ghanaian Cedi", symbol: "₵", emoji: "🇬🇭"),
        CurrencyInfo(code: "NGN", name: "Nigerian Naira", symbol: "₦", emoji: "🇳🇬"),
        CurrencyInfo(code: "ETB", name: "Ethiopian Birr", symbol: "Br", emoji: "🇪🇹"),
        CurrencyInfo(code: "TWD", name: "Taiwan Dollar", symbol: "NT$", emoji: "🇹🇼"),
        CurrencyInfo(code: "CLP", name: "Chilean Peso", symbol: "$", emoji: "🇨🇱"),
        CurrencyInfo(code: "PEN", name: "Peruvian Sol", symbol: "S/", emoji: "🇵🇪"),
        CurrencyInfo(code: "UYU", name: "Uruguayan Peso", symbol: "$", emoji: "🇺🇾"),
        CurrencyInfo(code: "PYG", name: "Paraguayan Guaraní", symbol: "₲", emoji: "🇵🇾"),
        CurrencyInfo(code: "BOB", name: "Bolivian Boliviano", symbol: "Bs", emoji: "🇧🇴"),
        CurrencyInfo(code: "GTQ", name: "Guatemalan Quetzal", symbol: "Q", emoji: "🇬🇹"),
        CurrencyInfo(code: "HNL", name: "Honduran Lempira", symbol: "L", emoji: "🇭🇳"),
        CurrencyInfo(code: "NIO", name: "Nicaraguan Córdoba", symbol: "C$", emoji: "🇳🇮"),
        CurrencyInfo(code: "CRC", name: "Costa Rican Colón", symbol: "₡", emoji: "🇨🇷"),
        CurrencyInfo(code: "PAB", name: "Panamanian Balboa", symbol: "B/.", emoji: "🇵🇦"),
        CurrencyInfo(code: "DOP", name: "Dominican Peso", symbol: "$", emoji: "🇩🇴"),
        CurrencyInfo(code: "JMD", name: "Jamaican Dollar", symbol: "J$", emoji: "🇯🇲"),
        CurrencyInfo(code: "BBD", name: "Barbadian Dollar", symbol: "$", emoji: "🇧🇧"),
        CurrencyInfo(code: "TTD", name: "Trinidad & Tobago Dollar", symbol: "TT$", emoji: "🇹🇹"),
        CurrencyInfo(code: "BSD", name: "Bahamian Dollar", symbol: "$", emoji: "🇧🇸"),
        CurrencyInfo(code: "BZD", name: "Belize Dollar", symbol: "BZ$", emoji: "🇧🇿"),
        CurrencyInfo(code: "GYD", name: "Guyanese Dollar", symbol: "$", emoji: "🇬🇾"),
        CurrencyInfo(code: "SRD", name: "Surinamese Dollar", symbol: "$", emoji: "🇸🇷"),
        CurrencyInfo(code: "FJD", name: "Fijian Dollar", symbol: "FJ$", emoji: "🇫🇯"),
        CurrencyInfo(code: "PGK", name: "Papua New Guinea Kina", symbol: "K", emoji: "🇵🇬"),
        CurrencyInfo(code: "SBD", name: "Solomon Islands Dollar", symbol: "$", emoji: "🇸🇧"),
        CurrencyInfo(code: "VUV", name: "Vanuatu Vatu", symbol: "VT", emoji: "🇻🇺"),
        CurrencyInfo(code: "WST", name: "Samoan Tala", symbol: "WS$", emoji: "🇼🇸"),
        CurrencyInfo(code: "TOP", name: "Tongan Paʻanga", symbol: "T$", emoji: "🇹🇴"),
        
        // Cryptocurrencies (only BTC and ETH as requested)
        CurrencyInfo(code: "BTC", name: "Bitcoin", symbol: "₿", emoji: "₿"),
        CurrencyInfo(code: "ETH", name: "Ethereum", symbol: "Ξ", emoji: "Ξ"),
        
        // Precious Metals (Troy Ounces)
        CurrencyInfo(code: "XAU", name: "Gold (Troy Ounce)", symbol: "Au", emoji: "🥇"),
        CurrencyInfo(code: "XAG", name: "Silver (Troy Ounce)", symbol: "Ag", emoji: "🥈"),
        CurrencyInfo(code: "XPT", name: "Platinum (Troy Ounce)", symbol: "Pt", emoji: "⚪"),
        CurrencyInfo(code: "XPD", name: "Palladium (Troy Ounce)", symbol: "Pd", emoji: "⚫"),
        
        // Commodities
        CurrencyInfo(code: "OIL", name: "Crude Oil (Barrel)", symbol: "🛢", emoji: "🛢️"),
        CurrencyInfo(code: "BRENT", name: "Brent Oil (Barrel)", symbol: "🛢", emoji: "⛽"),
        CurrencyInfo(code: "NGAS", name: "Natural Gas", symbol: "⛽", emoji: "🔥")
    ]
    
    static func currencyInfo(for code: String) -> CurrencyInfo {
        return supportedCurrencies.first { $0.code == code } ?? 
               CurrencyInfo(code: code, name: code, symbol: code, emoji: "💱")
    }
}

struct ConversionHistory {
    let id = UUID()
    let fromAmount: Decimal
    let fromCurrency: String
    let toAmount: Decimal
    let toCurrency: String
    let timestamp: Date
}