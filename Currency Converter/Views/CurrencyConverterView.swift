import SwiftUI
import Combine
import Foundation

struct CurrencyConverterView: View {
    /// View model using new modular architecture
    /// Why dependency injection: Enables testing and proper separation of concerns
    @StateObject private var viewModel = CurrencyConverterViewModel()
    
    /// Starred pairs manager (to be migrated to dependency injection in future)
    /// Why kept separate: This component works well as singleton for now
    @StateObject private var starredPairsManager = StarredPairsManager.shared
    
    /// Environment value for color scheme to support dark mode
    @Environment(\.colorScheme) private var colorScheme
    @State private var fromAmountText = "1"
    @State private var toAmountText = ""
    @State private var isEditingFromAmount = false
    @State private var isEditingToAmount = false
    @State private var showingSavedPairsDrawer = false
    @State private var showingRecentConversionsDrawer = false
    @State private var showingSettings = false
    @State private var showingFeedback = false
    @State private var currentTime = Date()
    @State private var keyboardHeight: CGFloat = 0
    @State private var isOffline = false
    @State private var isUsingSlowData = true // Free tier = slow updates by default
    @State private var cancellables = Set<AnyCancellable>()
    
    var body: some View {
        NavigationView {
            GeometryReader { geometry in
                ScrollView {
                VStack(spacing: 20) {
                    // Conversion table at top (hide when keyboard is up)
                    if keyboardHeight == 0, let rate = currentExchangeRate {
                        ConversionTableView(
                            fromCurrency: viewModel.fromCurrency,
                            toCurrency: viewModel.toCurrency,
                            exchangeRate: rate
                        )
                    }
                    
                    // Conversion rate and update info (hide when keyboard is up)
                    if keyboardHeight == 0, let rate = currentExchangeRate {
                        conversionRateInfo(rate: rate)
                    }
                    
                    // Main converter section
                    VStack(spacing: 16) {
                        // From line: "From" + currency selector + amount
                        fromSection
                        
                        // Action buttons row: star on left, swap on right
                        starButton
                        
                        // To line: "To" + currency selector + amount
                        toSection
                    }
                    .padding(20)
                    .background(
                        RoundedRectangle(cornerRadius: 20)
                            .fill(ColorTheme.secondaryBackground)
                            .shadow(color: ColorTheme.shadowColor(colorScheme: colorScheme), radius: 8, x: 0, y: 4)
                    )
                    
                    // Bottom sections (hide when keyboard is up)
                    if keyboardHeight == 0 {
                        VStack(spacing: 16) {
                            // Saved pairs button
                            savedPairsButton
                            
                            // Recent conversions button
                            recentConversionsButton
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 20)
                .padding(.bottom, keyboardHeight > 0 ? keyboardHeight - geometry.safeAreaInsets.bottom : 0)
            }
            // Tap outside input fields to dismiss keyboard
            .contentShape(Rectangle())
            .onTapGesture {
                // Dismiss keyboard when tapping in empty space
                dismissKeyboard()
            }
        }
        .background(ColorTheme.appBackground(colorScheme: colorScheme))
        .refreshable {
            // Refresh exchange rates when user pulls down
            await refreshData()
        }
        .onAppear {
            AppLogger.shared.logAppLifecycle("main_view_appeared", metadata: [
                "from_currency": AnyCodable(viewModel.fromCurrency),
                "to_currency": AnyCodable(viewModel.toCurrency)
            ])
            
            viewModel.refreshRates()
            updateTextFields()
            
            // Start timer to update relative time every minute
            Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { _ in
                currentTime = Date()
            }
            
            // Subscribe to offline status updates
            DependencyContainer.shared.getExchangeRateRepository().isOfflinePublisher
                .receive(on: DispatchQueue.main)
                .assign(to: \.isOffline, on: self)
                .store(in: &cancellables)
            
            // Subscribe to slow data status updates
            DependencyContainer.shared.getExchangeRateRepository().isUsingSlowDataPublisher
                .receive(on: DispatchQueue.main)
                .assign(to: \.isUsingSlowData, on: self)
                .store(in: &cancellables)
            
            // Listen for keyboard notifications
            NotificationCenter.default.addObserver(
                forName: UIResponder.keyboardWillShowNotification,
                object: nil,
                queue: .main
            ) { notification in
                if let keyboardFrame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect {
                    withAnimation(.easeInOut(duration: 0.3)) {
                        keyboardHeight = keyboardFrame.height
                    }
                    AppLogger.shared.debug("Keyboard shown", metadata: [
                        "keyboard_height": AnyCodable(keyboardFrame.height)
                    ], event: "keyboard_shown")
                }
            }
            
            NotificationCenter.default.addObserver(
                forName: UIResponder.keyboardWillHideNotification,
                object: nil,
                queue: .main
            ) { _ in
                withAnimation(.easeInOut(duration: 0.3)) {
                    keyboardHeight = 0
                }
                AppLogger.shared.debug("Keyboard hidden", event: "keyboard_hidden")
            }
        }
        .onChange(of: viewModel.fromAmount) {
            if !isEditingFromAmount {
                updateFromAmountText()
            }
        }
        .onChange(of: viewModel.toAmount) {
            if !isEditingToAmount {
                updateToAmountText()
            }
        }
        .onDisappear {
            NotificationCenter.default.removeObserver(self, name: UIResponder.keyboardWillShowNotification, object: nil)
            NotificationCenter.default.removeObserver(self, name: UIResponder.keyboardWillHideNotification, object: nil)
        }
        .sheet(isPresented: $showingSavedPairsDrawer) {
            SavedPairsDrawerView(
                isPresented: $showingSavedPairsDrawer,
                onSelectPair: { fromCurrency, toCurrency in
                    viewModel.fromCurrency = fromCurrency
                    viewModel.toCurrency = toCurrency
                    updateTextFields()
                },
                currentFromCurrency: viewModel.fromCurrency,
                currentToCurrency: viewModel.toCurrency,
                currentFromAmount: viewModel.fromAmount,
                currentToAmount: viewModel.toAmount
            )
        }
        .sheet(isPresented: $showingRecentConversionsDrawer) {
            RecentConversionsDrawerView(
                viewModel: viewModel,
                isPresented: $showingRecentConversionsDrawer
            )
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView()
        }
        .sheet(isPresented: $showingFeedback) {
            FeedbackView()
        }
        .toolbar {
            // Top navigation bar items
            ToolbarItem(placement: .navigationBarLeading) {
                Button(action: {
                    AppLogger.shared.logUserInteraction("feedback_button_tapped", screen: "main_converter")
                    showingFeedback = true
                }) {
                    Image(systemName: "megaphone")
                        .font(.body)
                        .foregroundColor(.secondary)
                }
            }
            
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: {
                    AppLogger.shared.logUserInteraction("settings_button_tapped", screen: "main_converter")
                    showingSettings = true
                }) {
                    Image(systemName: "gearshape")
                        .font(.body)
                        .foregroundColor(.secondary)
                }
            }
            
        }
        }
    }
    
    private var currentExchangeRate: Double? {
        guard let exchangeRateData = viewModel.lastUpdated != nil ? 
              DependencyContainer.shared.getExchangeRateRepository().getCurrentData() : nil,
              let fromRate = exchangeRateData.rates[viewModel.fromCurrency],
              let toRate = exchangeRateData.rates[viewModel.toCurrency],
              fromRate > 0 else {
            return nil
        }
        
        // Calculate the proper exchange rate from fromCurrency to toCurrency
        // Since rates are all relative to the base currency (USD), we need to convert
        return toRate / fromRate
    }
    
    private func conversionRateInfo(rate: Double) -> some View {
        HStack {
            // Combined rate and time information on one line from the left
            HStack(spacing: 4) {
                // Exchange rate first
                Text("1 \(viewModel.fromCurrency) = \(CurrencyConverter.shared.formatCurrencySmartly(Decimal(rate), currency: viewModel.toCurrency))")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                // Time information after the rate (if available)
                if let lastUpdated = viewModel.lastUpdated {
                    Text("as of \(relativeTimeString(from: lastUpdated))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                // Status symbols at the end
                HStack(spacing: 2) {
                    // Offline indicator: True network connectivity issues
                    if isOffline {
                        Image(systemName: "wifi.slash")
                            .font(.caption2)
                            .foregroundColor(.red)
                    }
                    
                    // Slow data indicator: Free tier, non-realtime updates
                    if isUsingSlowData {
                        Image(systemName: "clock")
                            .font(.caption2)
                            .foregroundColor(.orange)
                    }
                }
            }
            
            Spacer()
        }
        .padding(.horizontal, 4)
    }
    
    private func getCurrencyEmoji(for currency: String) -> String {
        return CurrencyInfo.currencyInfo(for: currency).emoji
    }
    
    private func relativeTimeString(from date: Date) -> String {
        // Why use currentTime: Forces UI updates when timer fires every minute
        // This ensures "5 minutes ago" becomes "6 minutes ago" automatically
        let now = currentTime
        let timeInterval = now.timeIntervalSince(date)
        let minutes = Int(timeInterval / 60)
        let hours = Int(timeInterval / 3600)
        let days = Int(timeInterval / 86400)
        
        // Why show different granularities: Provides appropriate precision
        // for different time ranges (seconds->minutes->hours->days->exact date)
        if timeInterval < 60 {
            return "just now"
        } else if minutes < 60 {
            return minutes == 1 ? "1 minute ago" : "\(minutes) minutes ago"
        } else if hours < 24 {
            return hours == 1 ? "1 hour ago" : "\(hours) hours ago"
        } else if days < 7 {
            return days == 1 ? "1 day ago" : "\(days) days ago"
        } else {
            // Why switch to exact date: For very old data, relative time becomes
            // less useful and exact date is more informative
            let formatter = DateFormatter()
            formatter.dateStyle = .short
            return formatter.string(from: date)
        }
    }
    
    private var fromSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("From")
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.secondary)
            
            HStack(spacing: 12) {
                CurrencySelector(
                    selectedCurrency: viewModel.fromCurrency,
                    availableCurrencies: viewModel.availableCurrencies,
                    onSelectionChange: { viewModel.fromCurrency = $0 }
                )
                
                // Amount input - compact version
                CompactAmountInputView(
                    text: $fromAmountText,
                    currency: viewModel.fromCurrency,
                    isEditing: $isEditingFromAmount,
                    onTextChange: { handleFromAmountChange($0) },
                    onEditingEnd: { viewModel.autoSaveConversionIfNeeded() }
                )
                .disabled(viewModel.isLoading)
            }
        }
    }
    
    private var starButton: some View {
        HStack {
            // Star button on the left
            Button(action: {
                let isCurrentlyStarred = starredPairsManager.isStarred(from: viewModel.fromCurrency, to: viewModel.toCurrency)
                let action = isCurrentlyStarred ? "unstar_pair" : "star_pair"
                
                AppLogger.shared.logUserInteraction(action, screen: "main_converter", metadata: [
                    "from_currency": AnyCodable(viewModel.fromCurrency),
                    "to_currency": AnyCodable(viewModel.toCurrency),
                    "was_starred": AnyCodable(isCurrentlyStarred)
                ])
                
                if isCurrentlyStarred {
                    starredPairsManager.removeStarredPair(from: viewModel.fromCurrency, to: viewModel.toCurrency)
                } else {
                    starredPairsManager.addStarredPair(from: viewModel.fromCurrency, to: viewModel.toCurrency)
                }
            }) {
                Image(systemName: starredPairsManager.isStarred(from: viewModel.fromCurrency, to: viewModel.toCurrency) ? "star.fill" : "star")
                    .font(.title2)
                    .foregroundColor(starredPairsManager.isStarred(from: viewModel.fromCurrency, to: viewModel.toCurrency) ? ColorTheme.favoriteColor : ColorTheme.secondaryText)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(ColorTheme.buttonBackground)
                            .shadow(color: ColorTheme.shadowColor(colorScheme: colorScheme), radius: 4, x: 0, y: 2)
                    )
            }
            
            Spacer()
            
            // Swap button on the right
            Button(action: {
                AppLogger.shared.logUserInteraction("currency_swap", screen: "main_converter", metadata: [
                    "from_currency": AnyCodable(viewModel.fromCurrency),
                    "to_currency": AnyCodable(viewModel.toCurrency),
                    "from_amount": AnyCodable(viewModel.fromAmount.description)
                ])
                
                withAnimation(.easeInOut(duration: 0.3)) {
                    viewModel.swapCurrencies()
                    updateTextFields()
                }
            }) {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.title2)
                    .foregroundColor(ColorTheme.fromCurrencyAccent)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(ColorTheme.buttonBackground)
                            .shadow(color: ColorTheme.shadowColor(colorScheme: colorScheme), radius: 4, x: 0, y: 2)
                    )
            }
            .disabled(viewModel.isLoading)
        }
    }
    
    private var toSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("To")
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.secondary)
            
            HStack(spacing: 12) {
                CurrencySelector(
                    selectedCurrency: viewModel.toCurrency,
                    availableCurrencies: viewModel.availableCurrencies,
                    onSelectionChange: { viewModel.toCurrency = $0 }
                )
                
                // To amount input - editable
                CompactAmountInputView(
                    text: $toAmountText,
                    currency: viewModel.toCurrency,
                    isEditing: $isEditingToAmount,
                    onTextChange: { handleToAmountChange($0) },
                    onEditingEnd: { viewModel.autoSaveConversionIfNeeded() }
                )
                .disabled(viewModel.isLoading)
            }
        }
    }
    
    
    private var savedPairsButton: some View {
        VStack(spacing: 0) {
            // Main button area - only opens drawer when no quick buttons are clicked
            Button(action: {
                AppLogger.shared.logUserInteraction("open_saved_pairs", screen: "main_converter", metadata: [
                    "saved_pairs_count": AnyCodable(starredPairsManager.starredPairs.count)
                ])
                showingSavedPairsDrawer = true
            }) {
                VStack(alignment: .leading, spacing: 8) {
                    // Header with icon and title
                    HStack {
                        Image(systemName: "star.fill")
                            .font(.body)
                            .foregroundColor(.yellow)
                        
                        Text("Saved Pairs")
                            .font(.body)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    // Full width quick select pairs
                    if starredPairsManager.starredPairs.isEmpty {
                        Text("No saved pairs")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else {
                        HStack(spacing: 8) {
                            // Show first 2 pairs as quick-switch buttons
                            ForEach(Array(starredPairsManager.starredPairs.prefix(2)), id: \.id) { pair in
                                let isCurrentPair = (pair.fromCurrency == viewModel.fromCurrency && pair.toCurrency == viewModel.toCurrency) ||
                                                   (pair.fromCurrency == viewModel.toCurrency && pair.toCurrency == viewModel.fromCurrency)
                                
                                Button(action: {
                                    viewModel.fromCurrency = pair.fromCurrency
                                    viewModel.toCurrency = pair.toCurrency
                                    updateTextFields()
                                }) {
                                    HStack(spacing: 4) {
                                        Text(getCurrencyEmoji(for: pair.fromCurrency))
                                            .font(.body)
                                        Image(systemName: "arrow.right")
                                            .font(.caption2)
                                            .foregroundColor(isCurrentPair ? .white : ColorTheme.fromCurrencyAccent)
                                        Text(getCurrencyEmoji(for: pair.toCurrency))
                                            .font(.body)
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6)
                                            .fill(isCurrentPair ? ColorTheme.fromCurrencyAccent : ColorTheme.fromCurrencyAccent.opacity(0.1))
                                            .stroke(isCurrentPair ? ColorTheme.fromCurrencyAccent : ColorTheme.fromCurrencyAccent.opacity(0.3), lineWidth: 0.5)
                                    )
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                            
                            Spacer()
                            
                            // Show more pairs indicator on the right
                            if starredPairsManager.starredPairs.count > 2 {
                                Button(action: {
                                    showingSavedPairsDrawer = true
                                }) {
                                    Text("+\(starredPairsManager.starredPairs.count - 2) more")
                                        .font(.caption)
                                        .foregroundColor(ColorTheme.fromCurrencyAccent)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(
                                            RoundedRectangle(cornerRadius: 6)
                                                .fill(ColorTheme.tertiaryBackground)
                                        )
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(ColorTheme.secondaryBackground)
                        .stroke(ColorTheme.border, lineWidth: 1)
                )
            }
            .buttonStyle(PlainButtonStyle())
        }
    }
    
    private var recentConversionsButton: some View {
        Button(action: {
            AppLogger.shared.logUserInteraction("open_recent_conversions", screen: "main_converter", metadata: [
                "conversions_count": AnyCodable(viewModel.conversionHistory.count)
            ])
            showingRecentConversionsDrawer = true
        }) {
            VStack(alignment: .leading, spacing: 8) {
                // Header with icon and title
                HStack {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.body)
                        .foregroundColor(.blue)
                    
                    Text("Recent Conversions")
                        .font(.body)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    
                    Spacer()
                    
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                // Recent conversions preview
                if viewModel.conversionHistory.isEmpty {
                    Text("No recent conversions")
                        .font(.caption)
                        .foregroundColor(.secondary)
                } else {
                    HStack(spacing: 8) {
                        // Show first 2 conversions as preview buttons
                        ForEach(Array(viewModel.conversionHistory.prefix(2)), id: \.id) { conversion in
                            Button(action: {
                                viewModel.selectConversion(conversion)
                                AppLogger.shared.logUserInteraction("select_recent_conversion", screen: "main_converter", metadata: [
                                    "from_currency": AnyCodable(conversion.fromCurrency),
                                    "to_currency": AnyCodable(conversion.toCurrency)
                                ])
                            }) {
                                HStack(spacing: 4) {
                                    // From currency and amount
                                    VStack(spacing: 1) {
                                        Text(getCurrencyEmoji(for: conversion.fromCurrency))
                                            .font(.caption)
                                        Text(CurrencyConverter.shared.formatCurrencySmartly(conversion.fromAmount, currency: conversion.fromCurrency))
                                            .font(.caption2)
                                            .foregroundColor(.primary)
                                            .lineLimit(1)
                                    }
                                    
                                    // Arrow
                                    Image(systemName: "arrow.right")
                                        .font(.caption2)
                                        .foregroundColor(ColorTheme.fromCurrencyAccent)
                                    
                                    // To currency and amount
                                    VStack(spacing: 1) {
                                        Text(getCurrencyEmoji(for: conversion.toCurrency))
                                            .font(.caption)
                                        Text(CurrencyConverter.shared.formatCurrencySmartly(conversion.toAmount, currency: conversion.toCurrency))
                                            .font(.caption2)
                                            .foregroundColor(.primary)
                                            .lineLimit(1)
                                    }
                                }
                                .padding(.horizontal, 6)
                                .padding(.vertical, 4)
                                .background(
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(ColorTheme.fromCurrencyAccent.opacity(0.1))
                                        .stroke(ColorTheme.fromCurrencyAccent.opacity(0.3), lineWidth: 0.5)
                                )
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                        
                        Spacer()
                        
                        // Show more conversions indicator
                        if viewModel.conversionHistory.count > 2 {
                            Button(action: {
                                showingRecentConversionsDrawer = true
                            }) {
                                Text("+\(viewModel.conversionHistory.count - 2) more")
                                    .font(.caption)
                                    .foregroundColor(ColorTheme.fromCurrencyAccent)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6)
                                            .fill(ColorTheme.tertiaryBackground)
                                    )
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(ColorTheme.secondaryBackground)
                    .stroke(ColorTheme.border, lineWidth: 1)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    
    private func updateTextFields() {
        updateFromAmountText()
        updateToAmountText()
    }
    
    private func updateFromAmountText() {
        if !isEditingFromAmount {
            fromAmountText = viewModel.formattedFromAmount()
        }
    }
    
    private func updateToAmountText() {
        if !isEditingToAmount {
            toAmountText = viewModel.formattedToAmount()
        }
    }
    
    private func handleFromAmountChange(_ text: String) {
        // Remove commas for parsing
        let cleanText = text.replacingOccurrences(of: ",", with: "")
        if let amount = Decimal(string: cleanText) {
            viewModel.fromAmount = amount
        }
    }
    
    private func handleToAmountChange(_ text: String) {
        // Remove commas for parsing
        let cleanText = text.replacingOccurrences(of: ",", with: "")
        
        // Handle empty text or zero - should result in zero for both fields
        if cleanText.isEmpty || cleanText == "0" || cleanText == "0.0" || cleanText == "0." {
            viewModel.fromAmount = 0
            updateFromAmountText()
            return
        }
        
        if let amount = Decimal(string: cleanText) {
            viewModel.updateToAmount(amount)
            updateFromAmountText()
        }
    }
    
    @MainActor
    private func refreshData() async {
        // Force refresh exchange rates by bypassing cache
        viewModel.refreshRates(forceRefresh: true)
        
        // Update the current time to refresh relative timestamps
        currentTime = Date()
        
        // Add a small delay to show the refresh animation
        try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds
    }
    
    private func dismissKeyboard() {
        // End editing state for both input fields
        isEditingFromAmount = false
        isEditingToAmount = false
        
        // Dismiss keyboard by removing focus from all text fields
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

#Preview {
    CurrencyConverterView()
}