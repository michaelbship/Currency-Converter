import Foundation
import Combine
import CoreData

class CurrencyConverterViewModel: ObservableObject {
    @Published var fromCurrency = "USD"
    @Published var toCurrency = "EUR"
    @Published var fromAmount: Decimal = 1.0
    @Published var toAmount: Decimal = 0.0
    @Published var isLoading = false
    @Published var error: String?
    @Published var conversionHistory: [ConversionHistory] = []
    
    // MARK: - Dependencies
    
    /// Currency conversion use case for business logic
    /// Why use case: Encapsulates all conversion-related business logic
    private let conversionUseCase: CurrencyConversionUseCase
    
    /// Configuration provider for app settings
    private let configuration: ConfigurationProviderProtocol
    
    /// Analytics provider for tracking user actions
    private let analyticsProvider: AnalyticsProviderProtocol?
    
    /// Core Data persistence controller
    private let persistenceController: PersistenceController
    
    private var cancellables = Set<AnyCancellable>()
    
    /// Prevents redundant calculations during rapid state changes
    private var isCalculating = false
    
    /// Disable auto-refresh for testing to prevent hanging
    private var disableAutoRefresh = false
    
    var availableCurrencies: [String] {
        return conversionUseCase.getAvailableCurrencies()
    }
    
    @Published var lastUpdated: Date?
    
    // MARK: - Initialization
    
    /// Initialize with dependencies
    /// Why dependency injection: Enables testing and flexible configuration
    init(
        conversionUseCase: CurrencyConversionUseCase = DependencyContainer.shared.getCurrencyConversionUseCase(),
        configuration: ConfigurationProviderProtocol = AppConfiguration.shared,
        analyticsProvider: AnalyticsProviderProtocol? = DependencyContainer.shared.getAnalyticsProvider(),
        persistenceController: PersistenceController = PersistenceController.shared,
        isTestMode: Bool = false
    ) {
        self.conversionUseCase = conversionUseCase
        self.configuration = configuration
        self.analyticsProvider = analyticsProvider
        self.persistenceController = persistenceController
        self.disableAutoRefresh = isTestMode
        
        setupBindings()
        loadPreferences()
        loadConversionHistory()
    }
    
    private func setupBindings() {
        // Bind to use case properties
        conversionUseCase.$currentExchangeData
            .debounce(for: .milliseconds(100), scheduler: RunLoop.main)
            .sink { [weak self] data in
                self?.lastUpdated = data?.timestamp
                self?.calculateConversion()
                
                // Debug output
                if let timestamp = data?.timestamp {
                    print("🕐 ViewModel: Updated lastUpdated to: \(timestamp)")
                }
            }
            .store(in: &cancellables)
        
        conversionUseCase.$isLoading
            .assign(to: \.isLoading, on: self)
            .store(in: &cancellables)
        
        conversionUseCase.$errorMessage
            .assign(to: \.error, on: self)
            .store(in: &cancellables)
        
        // Auto-calculate when from amount changes
        $fromAmount
            .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
            .sink { [weak self] _ in
                self?.calculateConversion()
            }
            .store(in: &cancellables)
        
        // Auto-calculate when currencies change (with debouncing to prevent rapid fire)
        Publishers.CombineLatest($fromCurrency, $toCurrency)
            .debounce(for: .milliseconds(100), scheduler: RunLoop.main)
            .sink { [weak self] _ in
                self?.calculateConversion()
                self?.savePreferences()
                // Only fetch new rates if cache is expired and we have different base currency
                self?.refreshRatesIfNeeded()
            }
            .store(in: &cancellables)
    }
    
    func swapCurrencies() {
        let tempCurrency = fromCurrency
        fromCurrency = toCurrency
        toCurrency = tempCurrency
        
        let tempAmount = fromAmount
        fromAmount = toAmount
        toAmount = tempAmount
        
        calculateConversion()
    }
    
    func updateToAmount(_ amount: Decimal) {
        let result = conversionUseCase.convertCurrency(
            amount: amount,
            from: toCurrency,
            to: fromCurrency
        )
        
        switch result {
        case .success(let conversionData):
            fromAmount = conversionData.convertedAmount
        case .failure:
            return
        }
    }
    
    func refreshRates(forceRefresh: Bool = false) {
        Task {
            print("🔄 ViewModel: Starting refresh with forceRefresh: \(forceRefresh)")
            await conversionUseCase.fetchExchangeRates(baseCurrency: fromCurrency, forceRefresh: forceRefresh)
            
            // Debug output
            if let data = conversionUseCase.currentExchangeData {
                print("✅ ViewModel: Got new data with timestamp: \(data.timestamp)")
                print("📅 ViewModel: Date string: \(data.date)")
                print("💱 ViewModel: Base currency: \(data.base)")
                print("🔢 ViewModel: Number of rates: \(data.rates.count)")
            } else {
                print("❌ ViewModel: No exchange data after refresh")
            }
        }
    }
    
    private func refreshRatesIfNeeded() {
        // Why this function exists: Minimizes API usage by only fetching when absolutely necessary.
        // Exchange rate APIs return all currency pairs for a base currency in one call
        // (e.g., USD->EUR, USD->JPY, USD->GBP all in one API response).
        
        // Skip auto-refresh in test mode to prevent hanging
        guard !disableAutoRefresh else { return }
        
        guard let currentData = conversionUseCase.currentExchangeData else {
            // Why fetch when no data: First time use or data was corrupted
            refreshRates()
            return
        }
        
        // Why check base currency: If user switches from USD->EUR to EUR->JPY,
        // we need EUR-based rates (EUR->USD, EUR->JPY) which requires a new API call.
        // But if they switch from USD->EUR to USD->JPY, we already have both rates.
        if currentData.base != fromCurrency {
            refreshRates()
        }
        // Why don't fetch otherwise: We already have the rates we need from the cached
        // API response. Even if cache is "expired", recent rates are better than no rates.
    }
    
    func saveConversion() {
        guard fromAmount > 0 && toAmount > 0 else { return }
        
        let conversion = ConversionHistory(
            fromAmount: fromAmount,
            fromCurrency: fromCurrency,
            toAmount: toAmount,
            toCurrency: toCurrency,
            timestamp: Date()
        )
        
        conversionHistory.insert(conversion, at: 0)
        
        // Keep only last 20 conversions
        if conversionHistory.count > 20 {
            conversionHistory = Array(conversionHistory.prefix(20))
        }
        
        saveConversionToCore(conversion)
    }
    
    func autoSaveConversionIfNeeded() {
        guard fromAmount > 0 && toAmount > 0 else { return }
        
        // Check if this conversion is significantly different from the last one
        if let lastConversion = conversionHistory.first {
            let isSamePair = lastConversion.fromCurrency == fromCurrency && lastConversion.toCurrency == toCurrency
            let amountDifference = abs(NSDecimalNumber(decimal: fromAmount - lastConversion.fromAmount).doubleValue)
            let timeDifference = Date().timeIntervalSince(lastConversion.timestamp)
            
            // Don't save if:
            // - Same currency pair and amount difference is less than 5% or 1 unit
            // - Time difference is less than 30 seconds
            if isSamePair {
                let threshold = max(1.0, NSDecimalNumber(decimal: lastConversion.fromAmount).doubleValue * 0.05)
                if amountDifference < threshold && timeDifference < 30 {
                    return
                }
            }
        }
        
        let conversion = ConversionHistory(
            fromAmount: fromAmount,
            fromCurrency: fromCurrency,
            toAmount: toAmount,
            toCurrency: toCurrency,
            timestamp: Date()
        )
        
        conversionHistory.insert(conversion, at: 0)
        
        // Keep only last 20 conversions
        if conversionHistory.count > 20 {
            conversionHistory = Array(conversionHistory.prefix(20))
        }
        
        saveConversionToCore(conversion)
    }
    
    func selectConversion(_ conversion: ConversionHistory) {
        fromCurrency = conversion.fromCurrency
        toCurrency = conversion.toCurrency
        fromAmount = conversion.fromAmount
        calculateConversion()
    }
    
    func clearConversionHistory() {
        conversionHistory.removeAll()
        clearConversionsFromCore()
    }
    
    func deleteConversions(at offsets: IndexSet) {
        for index in offsets {
            let conversion = conversionHistory[index]
            deleteConversionFromCore(conversion)
        }
        conversionHistory.remove(atOffsets: offsets)
    }
    
    private func calculateConversion() {
        // Prevent redundant calculations during rapid state changes
        guard !isCalculating else { return }
        isCalculating = true
        
        // Why this function is critical: Handles the core currency conversion logic
        // using cached exchange rate data. Works offline with previously fetched rates.
        
        let result = conversionUseCase.convertCurrency(
            amount: fromAmount,
            from: fromCurrency,
            to: toCurrency
        )
        
        switch result {
        case .success(let conversionData):
            let newAmount = conversionData.convertedAmount
            
            // Only update and track if the result actually changed
            if toAmount != newAmount {
                toAmount = newAmount
                error = nil
                
                // Track successful conversion (only for meaningful changes)
                analyticsProvider?.trackConversion(
                    from: fromCurrency,
                    to: toCurrency,
                    amount: conversionData.convertedAmount
                )
            }
            
        case .failure(let conversionError):
            toAmount = 0
            error = conversionError.localizedDescription
        }
        
        isCalculating = false
    }
    
    private func savePreferences() {
        UserDefaults.standard.set(fromCurrency, forKey: "preferred_from_currency")
        UserDefaults.standard.set(toCurrency, forKey: "preferred_to_currency")
    }
    
    private func loadPreferences() {
        fromCurrency = UserDefaults.standard.string(forKey: "preferred_from_currency") ?? "USD"
        toCurrency = UserDefaults.standard.string(forKey: "preferred_to_currency") ?? "EUR"
    }
    
    private func saveConversionToCore(_ conversion: ConversionHistory) {
        let context = persistenceController.container.viewContext
        let entity = ConversionEntity(context: context)
        
        entity.id = conversion.id
        entity.fromAmount = conversion.fromAmount as NSDecimalNumber
        entity.fromCurrency = conversion.fromCurrency
        entity.toAmount = conversion.toAmount as NSDecimalNumber
        entity.toCurrency = conversion.toCurrency
        entity.timestamp = conversion.timestamp
        
        do {
            try context.save()
        } catch {
            print("Failed to save conversion: \(error)")
        }
    }
    
    private func loadConversionHistory() {
        let context = persistenceController.container.viewContext
        let request: NSFetchRequest<ConversionEntity> = ConversionEntity.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \ConversionEntity.timestamp, ascending: false)]
        request.fetchLimit = 20
        
        do {
            let entities = try context.fetch(request)
            conversionHistory = entities.compactMap { entity in
                guard let id = entity.id,
                      let fromAmount = entity.fromAmount,
                      let fromCurrency = entity.fromCurrency,
                      let toAmount = entity.toAmount,
                      let toCurrency = entity.toCurrency,
                      let timestamp = entity.timestamp else {
                    return nil
                }
                
                return ConversionHistory(
                    fromAmount: fromAmount.decimalValue,
                    fromCurrency: fromCurrency,
                    toAmount: toAmount.decimalValue,
                    toCurrency: toCurrency,
                    timestamp: timestamp
                )
            }
        } catch {
            print("Failed to load conversion history: \(error)")
        }
    }
    
    private func clearConversionsFromCore() {
        let context = persistenceController.container.viewContext
        let request: NSFetchRequest<NSFetchRequestResult> = ConversionEntity.fetchRequest()
        let deleteRequest = NSBatchDeleteRequest(fetchRequest: request)
        
        do {
            try context.execute(deleteRequest)
            try context.save()
        } catch {
            print("Failed to clear conversions: \(error)")
        }
    }
    
    private func deleteConversionFromCore(_ conversion: ConversionHistory) {
        let context = persistenceController.container.viewContext
        let request: NSFetchRequest<ConversionEntity> = ConversionEntity.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", conversion.id as CVarArg)
        
        do {
            let entities = try context.fetch(request)
            for entity in entities {
                context.delete(entity)
            }
            try context.save()
        } catch {
            print("Failed to delete conversion: \(error)")
        }
    }
}

extension CurrencyConverterViewModel {
    func formattedFromAmount() -> String {
        return CurrencyConversionService.shared.formatNumberForInput(fromAmount)
    }
    
    func formattedToAmount() -> String {
        return CurrencyConversionService.shared.formatNumberForInput(toAmount)
    }
    
    func getCurrencyInfo(for code: String) -> CurrencyInfo {
        return conversionUseCase.getCurrencyInfo(for: code)
    }
}