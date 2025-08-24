import SwiftUI
import Foundation

struct SavedPairsDrawerView: View {
    @StateObject private var starredPairsManager = StarredPairsManager.shared
    @Binding var isPresented: Bool
    let onSelectPair: (String, String) -> Void
    
    // Current conversion context for showing calculated amounts
    let currentFromCurrency: String
    let currentToCurrency: String
    let currentFromAmount: Decimal
    let currentToAmount: Decimal
    
    var body: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 0) {
                // Header
                VStack(alignment: .leading, spacing: 8) {
                    Text("Saved Pairs")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)
                    
                    Text("\(starredPairsManager.starredPairs.count) pairs")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 16)
                
                Divider()
                
                // Pairs list
                if starredPairsManager.starredPairs.isEmpty {
                    VStack(spacing: 16) {
                        Spacer()
                        
                        Image(systemName: "star.slash")
                            .font(.system(size: 48))
                            .foregroundColor(.gray.opacity(0.5))
                        
                        Text("No saved pairs yet")
                            .font(.headline)
                            .foregroundColor(.secondary)
                        
                        Text("Star currency pairs to save them for quick access")
                            .font(.body)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 40)
                        
                        Spacer()
                    }
                } else {
                    List {
                        ForEach(starredPairsManager.starredPairs, id: \.id) { pair in
                            SavedPairRowView(
                                pair: pair,
                                currentFromCurrency: currentFromCurrency,
                                currentToCurrency: currentToCurrency,
                                currentFromAmount: currentFromAmount,
                                currentToAmount: currentToAmount,
                                onTap: {
                                    onSelectPair(pair.fromCurrency, pair.toCurrency)
                                    isPresented = false
                                },
                                onDelete: {
                                    withAnimation(.easeInOut(duration: 0.3)) {
                                        starredPairsManager.removeStarredPair(
                                            from: pair.fromCurrency,
                                            to: pair.toCurrency
                                        )
                                    }
                                }
                            )
                        }
                        .onDelete(perform: deletePairs)
                        .onMove(perform: movePairs)
                    }
                    .listStyle(PlainListStyle())
                }
                
                Spacer()
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        isPresented = false
                    }
                    .font(.body)
                    .fontWeight(.semibold)
                }
            }
        }
    }
    
    private func deletePairs(at offsets: IndexSet) {
        withAnimation(.easeInOut(duration: 0.3)) {
            for index in offsets {
                let pair = starredPairsManager.starredPairs[index]
                starredPairsManager.removeStarredPair(
                    from: pair.fromCurrency,
                    to: pair.toCurrency
                )
            }
        }
    }
    
    private func movePairs(from source: IndexSet, to destination: Int) {
        withAnimation(.easeInOut(duration: 0.3)) {
            starredPairsManager.movePair(from: source, to: destination)
        }
        
        AppLogger.shared.logUserInteraction("reorder_saved_pairs", screen: "saved_pairs_drawer", metadata: [
            "pairs_count": AnyCodable(starredPairsManager.starredPairs.count)
        ])
    }
}

struct SavedPairRowView: View {
    let pair: StarredCurrencyPair
    let currentFromCurrency: String
    let currentToCurrency: String
    let currentFromAmount: Decimal
    let currentToAmount: Decimal
    let onTap: () -> Void
    let onDelete: () -> Void
    
    private func getCurrencyEmoji(for currency: String) -> String {
        return CurrencyInfo.currencyInfo(for: currency).emoji
    }
    
    private func getCalculatedAmounts() -> (fromFormatted: String, toFormatted: String)? {
        // Check if either currency in the saved pair matches current conversion
        if pair.fromCurrency == currentFromCurrency {
            // Use current from amount, calculate to amount for this pair
            let fromFormatted = CurrencyConverter.shared.formatCurrencySmartly(currentFromAmount, currency: pair.fromCurrency)
            
            // Calculate what current amount would be in the saved pair's to currency
            if let rates = ExchangeRateService.shared.exchangeRateData?.rates,
               let fromRate = rates[pair.fromCurrency],
               let toRate = rates[pair.toCurrency],
               let convertedAmount = CurrencyConverter.shared.convert(
                amount: currentFromAmount,
                from: pair.fromCurrency,
                to: pair.toCurrency,
                using: rates
               ) {
                let toFormatted = CurrencyConverter.shared.formatCurrencySmartly(convertedAmount, currency: pair.toCurrency)
                return (fromFormatted, toFormatted)
            }
        } else if pair.fromCurrency == currentToCurrency {
            // Use current to amount as from amount for this pair
            let fromFormatted = CurrencyConverter.shared.formatCurrencySmartly(currentToAmount, currency: pair.fromCurrency)
            
            // Calculate what current to amount would be in the saved pair's to currency
            if let rates = ExchangeRateService.shared.exchangeRateData?.rates,
               let convertedAmount = CurrencyConverter.shared.convert(
                amount: currentToAmount,
                from: pair.fromCurrency,
                to: pair.toCurrency,
                using: rates
               ) {
                let toFormatted = CurrencyConverter.shared.formatCurrencySmartly(convertedAmount, currency: pair.toCurrency)
                return (fromFormatted, toFormatted)
            }
        } else if pair.toCurrency == currentFromCurrency {
            // Calculate what current from amount would be in the saved pair's from currency
            if let rates = ExchangeRateService.shared.exchangeRateData?.rates,
               let convertedAmount = CurrencyConverter.shared.convert(
                amount: currentFromAmount,
                from: currentFromCurrency,
                to: pair.fromCurrency,
                using: rates
               ) {
                let fromFormatted = CurrencyConverter.shared.formatCurrencySmartly(convertedAmount, currency: pair.fromCurrency)
                let toFormatted = CurrencyConverter.shared.formatCurrencySmartly(currentFromAmount, currency: pair.toCurrency)
                return (fromFormatted, toFormatted)
            }
        } else if pair.toCurrency == currentToCurrency {
            // Calculate what current to amount would be in the saved pair's from currency
            if let rates = ExchangeRateService.shared.exchangeRateData?.rates,
               let convertedAmount = CurrencyConverter.shared.convert(
                amount: currentToAmount,
                from: currentToCurrency,
                to: pair.fromCurrency,
                using: rates
               ) {
                let fromFormatted = CurrencyConverter.shared.formatCurrencySmartly(convertedAmount, currency: pair.fromCurrency)
                let toFormatted = CurrencyConverter.shared.formatCurrencySmartly(currentToAmount, currency: pair.toCurrency)
                return (fromFormatted, toFormatted)
            }
        }
        
        return nil
    }
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 16) {
                // Drag handle
                Image(systemName: "line.3.horizontal")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .padding(.leading, 4)
                
                // Currency pair display
                HStack(spacing: 12) {
                    VStack(spacing: 4) {
                        Text(getCurrencyEmoji(for: pair.fromCurrency))
                            .font(.title)
                        Text(pair.fromCurrency)
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                    }
                    
                    Image(systemName: "arrow.right")
                        .font(.title3)
                        .foregroundColor(ColorTheme.fromCurrencyAccent)
                    
                    VStack(spacing: 4) {
                        Text(getCurrencyEmoji(for: pair.toCurrency))
                            .font(.title)
                        Text(pair.toCurrency)
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                    }
                }
                
                Spacer()
                
                // Calculated amounts or pair description
                VStack(alignment: .trailing, spacing: 2) {
                    if let calculatedAmounts = getCalculatedAmounts() {
                        // From currency on top line
                        Text(calculatedAmounts.fromFormatted)
                            .font(.body)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)
                        // To currency on second line
                        Text(calculatedAmounts.toFormatted)
                            .font(.body)
                            .fontWeight(.medium)
                            .foregroundColor(.secondary)
                    } else {
                        Text("\(pair.fromCurrency) to \(pair.toCurrency)")
                            .font(.body)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)
                    }
                    
                    Text("Added \(pair.createdAt, style: .date)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                // Delete button
                Button(action: onDelete) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .foregroundColor(.gray.opacity(0.6))
                }
                .buttonStyle(PlainButtonStyle())
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 4)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

#Preview {
    @Previewable @State var isPresented = true
    
    return SavedPairsDrawerView(
        isPresented: $isPresented,
        onSelectPair: { from, to in
            print("Selected: \(from) -> \(to)")
        },
        currentFromCurrency: "USD",
        currentToCurrency: "EUR",
        currentFromAmount: 100,
        currentToAmount: 85
    )
}