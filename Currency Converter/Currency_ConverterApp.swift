import SwiftUI
import CoreData

@main
struct Currency_ConverterApp: App {
    let persistenceController = PersistenceController.shared
    
    init() {
        // Initialize logging system first
        setupLogging()
        
        // Additional initialization can go here
    }
    
    var body: some Scene {
        WindowGroup {
            SafeAppView()
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
        }
    }
    
    /// Setup structured JSON logging system
    /// Why early setup: Ensures all app initialization is logged
    private func setupLogging() {
        // Configure global logger
        let logger = AppLogger.shared
        
        // Set production log upload endpoint (configure as needed)
        // logger.setLogUploadEndpoint("https://your-log-endpoint.com/upload")
        
        // Log app startup
        logger.logAppLifecycle("app_init_started", metadata: [
            "launch_time": AnyCodable(Date().timeIntervalSince1970)
        ])
    }
}

struct SafeAppView: View {
    @State private var appState: AppState = .loading
    @State private var errorMessage: String?
    @Environment(\.colorScheme) private var colorScheme
    
    enum AppState {
        case loading
        case dependenciesReady
        case error(String)
    }
    
    var body: some View {
        switch appState {
        case .loading:
            VStack(spacing: 20) {
                Text("Currency Converter")
                    .font(.largeTitle)
                    .foregroundColor(ColorTheme.primaryAction)
                
                Text("Loading...")
                    .font(.title2)
                    .foregroundColor(ColorTheme.secondaryText)
                
                ProgressView()
                    .scaleEffect(1.5)
                    .progressViewStyle(CircularProgressViewStyle(tint: ColorTheme.primaryAction))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(ColorTheme.primaryBackground)
            .onAppear {
                loadDependenciesAsync()
            }
            
        case .dependenciesReady:
            CurrencyConverterView()
            
        case .error(let message):
            VStack(spacing: 20) {
                Text("Error Loading App")
                    .font(.title)
                    .foregroundColor(ColorTheme.errorText)
                
                Text(message)
                    .foregroundColor(ColorTheme.secondaryText)
                    .multilineTextAlignment(.center)
                
                Button("Retry") {
                    appState = .loading
                    loadDependenciesAsync()
                }
                .padding()
                .background(ColorTheme.primaryAction)
                .foregroundColor(ColorTheme.primaryBackground)
                .cornerRadius(10)
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(ColorTheme.primaryBackground)
        }
    }
    
    private func loadDependenciesAsync() {
        let performanceLogger = PerformanceLogger(operation: "dependency_loading")
        AppLogger.shared.info("Starting dependency loading", event: "dependency_loading_started")
        
        Task {
            do {
                // Load dependencies in background thread
                await Task.detached {
                    AppLogger.shared.debug("Loading app configuration", event: "loading_app_config")
                    let _ = AppConfiguration.shared
                    
                    AppLogger.shared.debug("Loading dependency container", event: "loading_dependency_container")
                    let container = DependencyContainer.shared
                    
                    AppLogger.shared.debug("Loading network provider", event: "loading_network_provider")
                    let _ = container.getNetworkProvider()
                    
                    AppLogger.shared.debug("Loading cache provider", event: "loading_cache_provider")
                    let _ = container.getCacheProvider()
                    
                    AppLogger.shared.debug("Loading currency conversion service", event: "loading_conversion_service")
                    let _ = container.getCurrencyConversionService()
                    
                    AppLogger.shared.debug("Loading exchange rate repository", event: "loading_exchange_repository")
                    let _ = container.getExchangeRateRepository()
                    
                    AppLogger.shared.debug("Loading currency conversion use case", event: "loading_conversion_usecase")
                    let _ = container.getCurrencyConversionUseCase()
                }.value
                
                // If we get here, all dependencies loaded successfully
                await MainActor.run {
                    performanceLogger.finish(additionalMetadata: ["success": AnyCodable(true)])
                    AppLogger.shared.logAppLifecycle("dependencies_loaded", metadata: [
                        "success": AnyCodable(true)
                    ])
                    appState = .dependenciesReady
                }
                
            } catch {
                await MainActor.run {
                    performanceLogger.finish(additionalMetadata: ["success": AnyCodable(false)])
                    AppLogger.shared.logError(error, context: "Dependency loading failed")
                    appState = .error("Failed to load dependencies: \(error.localizedDescription)")
                }
            }
        }
    }
}