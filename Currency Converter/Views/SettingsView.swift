import SwiftUI

/// Main settings view for app configuration
/// Why settings: Allows users to customize app behavior and preferences
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    
    // User preferences
    @State private var defaultFromCurrency = UserDefaults.standard.string(forKey: "preferred_from_currency") ?? "USD"
    @State private var defaultToCurrency = UserDefaults.standard.string(forKey: "preferred_to_currency") ?? "EUR"
    @State private var decimalPointOverride = UserDefaults.standard.integer(forKey: "decimal_point_override")
    @State private var enableDecimalOverride = UserDefaults.standard.bool(forKey: "enable_decimal_override")
    @State private var useInternationalNotation = UserDefaults.standard.bool(forKey: "use_international_notation")
    @State private var customDecimalPlaces = UserDefaults.standard.integer(forKey: "custom_decimal_places")
    @State private var enableCustomDecimalPlaces = UserDefaults.standard.bool(forKey: "enable_custom_decimal_places")
    
    // Available currencies for selection - use the full curated list
    private var availableCurrencies: [String] {
        CurrencyInfo.supportedCurrencies.map { $0.code }.sorted()
    }
    
    var body: some View {
        NavigationView {
            List {
                Section("Currency Preferences") {
                    HStack {
                        Text("Default From Currency")
                        Spacer()
                        Picker("", selection: $defaultFromCurrency) {
                            ForEach(availableCurrencies, id: \.self) { currency in
                                Text("\(CurrencyInfo.currencyInfo(for: currency).emoji) \(currency)")
                                    .tag(currency)
                            }
                        }
                        .pickerStyle(MenuPickerStyle())
                    }
                    
                    HStack {
                        Text("Default To Currency")
                        Spacer()
                        Picker("", selection: $defaultToCurrency) {
                            ForEach(availableCurrencies, id: \.self) { currency in
                                Text("\(CurrencyInfo.currencyInfo(for: currency).emoji) \(currency)")
                                    .tag(currency)
                            }
                        }
                        .pickerStyle(MenuPickerStyle())
                    }
                }
                
                Section("Number Format") {
                    Toggle("International Notation", isOn: $useInternationalNotation)
                    
                    if useInternationalNotation {
                        Text("Uses comma as decimal separator (1.000,50) instead of American notation (1,000.50)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    Toggle("Custom Decimal Places", isOn: $enableCustomDecimalPlaces)
                    
                    if enableCustomDecimalPlaces {
                        HStack {
                            Text("Decimal Places")
                            Spacer()
                            Picker("", selection: $customDecimalPlaces) {
                                ForEach(0...6, id: \.self) { places in
                                    Text("\(places)").tag(places)
                                }
                            }
                            .pickerStyle(MenuPickerStyle())
                        }
                        
                        Text("Force all currencies to use \(customDecimalPlaces) decimal places")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                Section("Legacy Options") {
                    Toggle("Override Decimal Places (Legacy)", isOn: $enableDecimalOverride)
                    
                    if enableDecimalOverride {
                        HStack {
                            Text("Legacy Decimal Places")
                            Spacer()
                            Picker("", selection: $decimalPointOverride) {
                                ForEach(0...8, id: \.self) { places in
                                    Text("\(places) places").tag(places)
                                }
                            }
                            .pickerStyle(MenuPickerStyle())
                        }
                        
                        Text("Legacy setting - use 'Custom Decimal Places' above instead")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                Section("Premium Features") {
                    Button(action: {
                        handleUpgradeAction()
                    }) {
                        HStack {
                            Image(systemName: "crown.fill")
                                .foregroundColor(.yellow)
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Upgrade to Pro")
                                    .font(.body)
                                    .fontWeight(.medium)
                                    .foregroundColor(.primary)
                                
                                Text("Unlock premium features and unlimited conversions")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                            
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                
                Section("About") {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")
                            .foregroundColor(.secondary)
                    }
                    
                    HStack {
                        Text("Build")
                        Spacer()
                        Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1")
                            .foregroundColor(.secondary)
                    }
                }
                
                #if DEBUG
                Section("Debug") {
                    NavigationLink("Debug Settings") {
                        DebugSettingsView()
                    }
                }
                #endif
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        saveSettings()
                        dismiss()
                    }
                }
            }
        }
        .onAppear {
            AppLogger.shared.logUserInteraction("settings_opened", screen: "settings")
        }
    }
    
    private func saveSettings() {
        // Save currency preferences
        UserDefaults.standard.set(defaultFromCurrency, forKey: "preferred_from_currency")
        UserDefaults.standard.set(defaultToCurrency, forKey: "preferred_to_currency")
        
        // Save number format settings
        UserDefaults.standard.set(useInternationalNotation, forKey: "use_international_notation")
        UserDefaults.standard.set(enableCustomDecimalPlaces, forKey: "enable_custom_decimal_places")
        UserDefaults.standard.set(customDecimalPlaces, forKey: "custom_decimal_places")
        
        // Save legacy decimal override settings
        UserDefaults.standard.set(enableDecimalOverride, forKey: "enable_decimal_override")
        UserDefaults.standard.set(decimalPointOverride, forKey: "decimal_point_override")
        
        AppLogger.shared.logUserInteraction("settings_saved", screen: "settings", metadata: [
            "default_from": AnyCodable(defaultFromCurrency),
            "default_to": AnyCodable(defaultToCurrency),
            "international_notation": AnyCodable(useInternationalNotation),
            "custom_decimal_places": AnyCodable(enableCustomDecimalPlaces),
            "decimal_places": AnyCodable(customDecimalPlaces),
            "legacy_decimal_override": AnyCodable(enableDecimalOverride)
        ])
    }
    
    private func handleUpgradeAction() {
        AppLogger.shared.logUserInteraction("upgrade_tapped", screen: "settings")
        
        // Here you would implement your upgrade flow
        // For now, we'll just log the action
        
        // Example implementation:
        // 1. Check current subscription status
        // 2. Present StoreKit purchase flow
        // 3. Handle purchase completion
        
        // Placeholder implementation
        let alert = UIAlertController(
            title: "Upgrade to Pro",
            message: "Premium features coming soon! Thank you for your interest.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            window.rootViewController?.present(alert, animated: true)
        }
    }
}

#Preview {
    SettingsView()
}