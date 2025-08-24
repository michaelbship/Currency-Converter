import SwiftUI
import Foundation

struct ConversionTableView: View {
    let fromCurrency: String
    let toCurrency: String
    let exchangeRate: Double
    
    @Environment(\.colorScheme) private var colorScheme
    
    private var baseAmount: Double {
        getBaseAmount(for: fromCurrency)
    }
    
    private var displayValues: [Double] {
        generateValues(base: baseAmount)
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("\(getCurrencyEmoji(for: fromCurrency)) \(fromCurrency)")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Spacer()
                
                Text("\(getCurrencyEmoji(for: toCurrency)) \(toCurrency)")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(ColorTheme.tertiaryBackground)
            
            // Conversion rows - only show first 6 for compactness
            ForEach(Array(displayValues.prefix(6).enumerated()), id: \.offset) { index, value in
                HStack {
                    Text(CurrencyConverter.shared.formatCurrencySmartly(Decimal(value), currency: fromCurrency))
                        .font(.caption)
                        .foregroundColor(.primary)
                    
                    Spacer()
                    
                    Text(CurrencyConverter.shared.formatCurrencySmartly(Decimal(value * exchangeRate), currency: toCurrency))
                        .font(.caption)
                        .foregroundColor(.primary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(index % 2 == 1 ? ColorTheme.tertiaryBackground : Color.clear)
            }
        }
        .background(ColorTheme.secondaryBackground)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .shadow(color: ColorTheme.shadowColor(colorScheme: colorScheme), radius: 2, x: 0, y: 1)
    }
    
    private func getBaseAmount(for currency: String) -> Double {
        let baseAmounts: [String: Double] = [
            "USD": 1, "EUR": 1, "JPY": 100, "GBP": 1, "AUD": 1, "CAD": 1,
            "CHF": 10, "CNY": 10, "SEK": 10, "NZD": 1, "MXN": 20, "SGD": 2,
            "HKD": 10, "NOK": 10, "KRW": 1000, "TRY": 5, "RUB": 100, "INR": 100,
            "BRL": 5, "ZAR": 20, "PLN": 5, "CZK": 25, "HUF": 500, "RON": 5,
            "BGN": 2, "HRK": 10, "DKK": 10, "ISK": 200, "THB": 50, "PHP": 100,
            "MYR": 5, "IDR": 20000, "VND": 30000, "ILS": 5, "AED": 5, "SAR": 5,
            "EGP": 50, "MAD": 15, "TND": 5, "KES": 200, "UGX": 5000, "GHS": 10,
            "NGN": 1000, "XOF": 1000, "XAF": 1000, "ETB": 100, "TWD": 50,
            "CLP": 1500, "COP": 8000, "PEN": 7, "UYU": 80, "PYG": 10000,
            "BOB": 15, "GTQ": 15, "HNL": 50, "NIO": 70, "CRC": 1000, "PAB": 2,
            "DOP": 100, "JMD": 300, "BBD": 4, "XCD": 5, "TTD": 15, "BSD": 2,
            "BZD": 4, "GYD": 400, "SRD": 40, "FJD": 4, "PGK": 7, "SBD": 15,
            "VUV": 200, "WST": 5, "TOP": 4, "KYD": 2, "BMD": 2, "AWG": 3,
            "ANG": 3, "CUP": 50, "HTG": 200, "ALL": 200, "MKD": 100, "RSD": 200,
            "BAM": 3, "MDL": 35, "UAH": 60, "BYN": 5, "GEL": 5, "AMD": 800,
            "AZN": 3, "KZT": 800, "KGS": 150, "UZS": 20000, "TJS": 20, "TMT": 7,
            "AFN": 150, "PKR": 500, "LKR": 600, "BDT": 200, "NPR": 250, "BTN": 150,
            "MVR": 30, "MMK": 4000, "KHR": 8000, "LAK": 30000, "IRR": 80000,
            "IQD": 2500, "JOD": 1, "KWD": 1, "BHD": 1, "QAR": 7, "OMR": 1
        ]
        return baseAmounts[currency] ?? 1
    }
    
    private func generateValues(base: Double) -> [Double] {
        return [
            base * 1,
            base * 2,
            base * 3,
            base * 4,
            base * 5,
            base * 10,
            base * 100,
            base * 500,
            base * 1000
        ]
    }
    
    
    private func getCurrencyEmoji(for currency: String) -> String {
        return CurrencyInfo.currencyInfo(for: currency).emoji
    }
}

#Preview {
    ConversionTableView(
        fromCurrency: "USD",
        toCurrency: "EUR",
        exchangeRate: 0.85
    )
    .padding()
}