import SwiftUI

struct CurrencySelector: View {
    let selectedCurrency: String
    let availableCurrencies: [String]
    let onSelectionChange: (String) -> Void
    
    @State private var isShowingPicker = false
    
    var body: some View {
        Button(action: {
            isShowingPicker.toggle()
        }) {
            HStack(spacing: 8) {
                Text(getCurrencyInfo(for: selectedCurrency).emoji)
                    .font(.title3)
                
                Text(selectedCurrency)
                    .font(.body)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Image(systemName: "chevron.down")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.gray.opacity(0.08))
                    .stroke(Color.gray.opacity(0.2), lineWidth: 1)
            )
        }
        .sheet(isPresented: $isShowingPicker) {
            CurrencyPickerView(
                selectedCurrency: selectedCurrency,
                availableCurrencies: availableCurrencies,
                onSelectionChange: onSelectionChange,
                isPresented: $isShowingPicker
            )
        }
    }
    
    private func getCurrencyInfo(for code: String) -> CurrencyInfo {
        return CurrencyInfo.currencyInfo(for: code)
    }
}

struct CurrencyPickerView: View {
    let selectedCurrency: String
    let availableCurrencies: [String]
    let onSelectionChange: (String) -> Void
    @Binding var isPresented: Bool
    
    @State private var searchText = ""
    
    private var filteredCurrencies: [String] {
        let baseList: [String]
        
        if searchText.isEmpty {
            // When no search, prioritize recently used currencies
            let recentlyUsed = getRecentlyUsedCurrencies()
            let remainingCurrencies = availableCurrencies.filter { !recentlyUsed.contains($0) }
            baseList = recentlyUsed + remainingCurrencies.sorted()
        } else {
            baseList = availableCurrencies.filter { currency in
                let info = CurrencyInfo.currencyInfo(for: currency)
                let searchTerm = searchText.lowercased()
                
                // Search by currency code (e.g., "SEK")
                let matchesCode = currency.lowercased().contains(searchTerm)
                
                // Search by currency name (e.g., "Swedish Krona")
                let matchesName = info.name.lowercased().contains(searchTerm)
                
                // Search by country name (e.g., "Sweden" -> "Swedish Krona")
                let matchesCountry = getCountryNames(for: currency).contains { countryName in
                    countryName.lowercased().contains(searchTerm)
                }
                
                return matchesCode || matchesName || matchesCountry
            }
        }
        
        return baseList
    }
    
    var body: some View {
        NavigationView {
            VStack {
                SearchBar(text: $searchText)
                    .padding(.horizontal)
                
                List(filteredCurrencies, id: \.self) { currency in
                    CurrencyRow(
                        currency: currency,
                        isSelected: currency == selectedCurrency
                    )
                    .contentShape(Rectangle())
                    .onTapGesture {
                        // Track currency usage for prioritization
                        CurrencyPickerView.trackCurrencyUsage(currency)
                        onSelectionChange(currency)
                        isPresented = false
                    }
                }
            }
            .navigationTitle("Select Currency")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        isPresented = false
                    }
                }
            }
        }
    }
    
    private func getRecentlyUsedCurrencies() -> [String] {
        let recentlyUsed = UserDefaults.standard.array(forKey: "recently_used_currencies") as? [String] ?? []
        return Array(recentlyUsed.prefix(3)) // Only take the 3 most recent
    }
    
    private func getCountryNames(for currencyCode: String) -> [String] {
        // Map currency codes to their associated country names
        // This allows searching for "Sweden" to find "SEK" (Swedish Krona)
        let countryMap: [String: [String]] = [
            "USD": ["United States", "America", "USA"],
            "EUR": ["Europe", "European Union", "EU"],
            "GBP": ["United Kingdom", "Britain", "UK", "England"],
            "JPY": ["Japan"],
            "CAD": ["Canada"],
            "AUD": ["Australia"],
            "CHF": ["Switzerland"],
            "CNY": ["China"],
            "INR": ["India"],
            "BRL": ["Brazil"],
            "RUB": ["Russia"],
            "KRW": ["South Korea", "Korea"],
            "MXN": ["Mexico"],
            "ARS": ["Argentina"],
            "SGD": ["Singapore"],
            "HKD": ["Hong Kong"],
            "SEK": ["Sweden"],
            "NOK": ["Norway"],
            "ZAR": ["South Africa"],
            "COP": ["Colombia"],
            "TRY": ["Turkey"],
            "NZD": ["New Zealand"],
            "DKK": ["Denmark"],
            "PLN": ["Poland"],
            "CZK": ["Czech Republic", "Czechia"],
            "HUF": ["Hungary"],
            "RON": ["Romania"],
            "BGN": ["Bulgaria"],
            "HRK": ["Croatia"],
            "ILS": ["Israel"],
            "AED": ["UAE", "United Arab Emirates", "Emirates"],
            "SAR": ["Saudi Arabia"],
            "THB": ["Thailand"],
            "MYR": ["Malaysia"],
            "IDR": ["Indonesia"],
            "PHP": ["Philippines"],
            "VND": ["Vietnam"],
            "ISK": ["Iceland"],
            "EGP": ["Egypt"],
            "MAD": ["Morocco"],
            "TND": ["Tunisia"],
            "KES": ["Kenya"],
            "UGX": ["Uganda"],
            "GHS": ["Ghana"],
            "NGN": ["Nigeria"],
            "ETB": ["Ethiopia"],
            "TWD": ["Taiwan"],
            "CLP": ["Chile"],
            "PEN": ["Peru"],
            "UYU": ["Uruguay"],
            "PYG": ["Paraguay"],
            "BOB": ["Bolivia"],
            "GTQ": ["Guatemala"],
            "HNL": ["Honduras"],
            "NIO": ["Nicaragua"],
            "CRC": ["Costa Rica"],
            "PAB": ["Panama"],
            "DOP": ["Dominican Republic"],
            "JMD": ["Jamaica"],
            "BBD": ["Barbados"],
            "TTD": ["Trinidad and Tobago", "Trinidad"],
            "BSD": ["Bahamas"],
            "BZD": ["Belize"],
            "GYD": ["Guyana"],
            "SRD": ["Suriname"],
            "FJD": ["Fiji"],
            "PGK": ["Papua New Guinea"],
            "SBD": ["Solomon Islands"],
            "VUV": ["Vanuatu"],
            "WST": ["Samoa"],
            "TOP": ["Tonga"]
        ]
        
        return countryMap[currencyCode] ?? []
    }
}

// MARK: - Recently Used Currency Tracking
extension CurrencyPickerView {
    static func trackCurrencyUsage(_ currency: String) {
        var recentlyUsed = UserDefaults.standard.array(forKey: "recently_used_currencies") as? [String] ?? []
        
        // Remove currency if it already exists
        recentlyUsed.removeAll { $0 == currency }
        
        // Add to front
        recentlyUsed.insert(currency, at: 0)
        
        // Keep only the 10 most recent (but display only 3)
        recentlyUsed = Array(recentlyUsed.prefix(10))
        
        UserDefaults.standard.set(recentlyUsed, forKey: "recently_used_currencies")
    }
}

struct CurrencyRow: View {
    let currency: String
    let isSelected: Bool
    
    private var currencyInfo: CurrencyInfo {
        CurrencyInfo.currencyInfo(for: currency)
    }
    
    private var isRecentlyUsed: Bool {
        let recentlyUsed = UserDefaults.standard.array(forKey: "recently_used_currencies") as? [String] ?? []
        return Array(recentlyUsed.prefix(3)).contains(currency)
    }
    
    var body: some View {
        HStack {
            Text(currencyInfo.emoji)
                .font(.title2)
            
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(currency)
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    if isRecentlyUsed {
                        Image(systemName: "clock.fill")
                            .font(.caption2)
                            .foregroundColor(ColorTheme.fromCurrencyAccent)
                    }
                }
                
                Text(currencyInfo.name)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            if isSelected {
                Image(systemName: "checkmark")
                    .foregroundColor(ColorTheme.fromCurrencyAccent)
                    .font(.body)
            }
        }
        .padding(.vertical, 4)
    }
}

struct SearchBar: View {
    @Binding var text: String
    @FocusState private var isFocused: Bool
    
    var body: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.secondary)
            
            TextField("Search currencies...", text: $text)
                .textFieldStyle(RoundedBorderTextFieldStyle())
                .focused($isFocused)
                .onAppear {
                    // Auto-focus the search field immediately when it appears
                    isFocused = true
                }
        }
    }
}

#Preview {
    CurrencySelector(
        selectedCurrency: "USD",
        availableCurrencies: ["USD", "EUR", "GBP", "JPY"],
        onSelectionChange: { _ in }
    )
}