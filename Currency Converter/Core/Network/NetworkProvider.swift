import Foundation
import Network
import Combine

// MARK: - URL Session Network Provider

/// Concrete implementation of network provider using URLSession
/// Why URLSession: Native iOS networking with good performance and reliability
/// Why separate implementation: Enables testing with mock network provider
final class URLSessionNetworkProvider: NetworkProviderProtocol {
    
    // MARK: - Properties
    
    /// URLSession for network requests
    /// Why custom session: Allows configuration of timeouts, caching, etc.
    private let session: URLSession
    
    /// Network path monitor for connectivity checking
    /// Why NWPathMonitor: Provides real-time network status updates
    private let networkMonitor = NWPathMonitor()
    
    /// Queue for network monitoring
    private let networkQueue = DispatchQueue(label: "NetworkMonitor", qos: .utility)
    
    /// Current network availability status
    /// Why @Published: Enables reactive UI updates based on connectivity
    @Published private var isNetworkConnected: Bool = true
    
    /// Combine cancellables for memory management
    private var cancellables = Set<AnyCancellable>()
    
    // MARK: - Protocol Properties
    
    var networkStatusPublisher: AnyPublisher<Bool, Never> {
        $isNetworkConnected.eraseToAnyPublisher()
    }
    
    // MARK: - Initialization
    
    /// Initialize with custom URLSession configuration
    /// Why configurable: Different environments might need different network settings
    init(configuration: URLSessionConfiguration = .default) {
        // Configure session for optimal performance
        configuration.timeoutIntervalForRequest = AppConfiguration.shared.getNetworkTimeout()
        configuration.timeoutIntervalForResource = AppConfiguration.shared.getNetworkTimeout() * 2
        configuration.waitsForConnectivity = true
        configuration.allowsCellularAccess = true
        
        // Cache policy for better performance
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.urlCache = URLCache(
            memoryCapacity: 10 * 1024 * 1024, // 10MB memory
            diskCapacity: 50 * 1024 * 1024,   // 50MB disk
            diskPath: "exchange_rate_cache"
        )
        
        self.session = URLSession(configuration: configuration)
        
        setupNetworkMonitoring()
    }
    
    // MARK: - NetworkProviderProtocol Implementation
    
    func performRequest(_ request: URLRequest) async throws -> Data {
        // Check network availability before making request
        guard isNetworkConnected else {
            throw NetworkError.noConnection
        }
        
        // Add standard headers if not present
        var modifiedRequest = request
        if modifiedRequest.value(forHTTPHeaderField: "User-Agent") == nil {
            modifiedRequest.setValue("Currency-Converter-iOS/1.0", forHTTPHeaderField: "User-Agent")
        }
        
        do {
            let (data, response) = try await session.data(for: modifiedRequest)
            
            // Validate HTTP response
            guard let httpResponse = response as? HTTPURLResponse else {
                throw NetworkError.invalidResponse
            }
            
            // Handle HTTP status codes
            switch httpResponse.statusCode {
            case 200...299:
                return data
            case 429:
                throw NetworkError.rateLimitExceeded
            case 401:
                throw NetworkError.unauthorized
            case 403:
                throw NetworkError.forbidden
            case 404:
                throw NetworkError.notFound
            case 500...599:
                throw NetworkError.serverError(httpResponse.statusCode)
            default:
                throw NetworkError.httpError(httpResponse.statusCode)
            }
            
        } catch let error as NetworkError {
            throw error
        } catch {
            // Handle URLSession errors
            if let urlError = error as? URLError {
                throw mapURLError(urlError)
            } else {
                throw NetworkError.unknown(error)
            }
        }
    }
    
    func isNetworkAvailable() -> Bool {
        return isNetworkConnected
    }
    
    // MARK: - Private Methods
    
    /// Setup network connectivity monitoring
    /// Why monitoring: Enables proactive network failure handling
    private func setupNetworkMonitoring() {
        networkMonitor.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async {
                self?.isNetworkConnected = (path.status == .satisfied)
            }
        }
        networkMonitor.start(queue: networkQueue)
    }
    
    /// Map URLError to our custom NetworkError
    /// Why mapping: Provides consistent error handling across the app
    private func mapURLError(_ urlError: URLError) -> NetworkError {
        switch urlError.code {
        case .notConnectedToInternet, .networkConnectionLost:
            return .noConnection
        case .timedOut:
            return .timeout
        case .cannotFindHost, .cannotConnectToHost:
            return .hostUnreachable
        case .badURL:
            return .invalidURL
        case .cancelled:
            return .cancelled
        default:
            return .unknown(urlError)
        }
    }
}

// MARK: - Mock Network Provider

/// Mock implementation for testing
/// Why mock: Enables testing without actual network calls and predictable test results
final class MockNetworkProvider: NetworkProviderProtocol {
    
    // MARK: - Properties
    
    /// Mock responses keyed by URL
    /// Why dictionary: Allows configuring different responses for different URLs
    private var mockResponses: [String: MockResponse] = [:]
    
    /// Simulated network availability
    /// Why configurable: Enables testing offline scenarios
    private var simulatedNetworkAvailable: Bool = true
    
    /// Publisher for network status
    private let networkStatusSubject = CurrentValueSubject<Bool, Never>(true)
    
    var networkStatusPublisher: AnyPublisher<Bool, Never> {
        networkStatusSubject.eraseToAnyPublisher()
    }
    
    // MARK: - Public Methods
    
    /// Configure mock response for a URL
    /// Why configurable: Enables testing different API responses and error scenarios
    func setMockResponse(for url: String, response: MockResponse) {
        mockResponses[url] = response
    }
    
    /// Simulate network availability change
    /// Why simulation: Enables testing network state transitions
    func setNetworkAvailable(_ available: Bool) {
        simulatedNetworkAvailable = available
        networkStatusSubject.send(available)
    }
    
    // MARK: - NetworkProviderProtocol Implementation
    
    func performRequest(_ request: URLRequest) async throws -> Data {
        guard simulatedNetworkAvailable else {
            throw NetworkError.noConnection
        }
        
        guard let url = request.url?.absoluteString else {
            throw NetworkError.invalidURL
        }
        
        guard let mockResponse = mockResponses[url] else {
            throw NetworkError.notFound
        }
        
        // Simulate network delay
        if mockResponse.delay > 0 {
            try await Task.sleep(nanoseconds: UInt64(mockResponse.delay * 1_000_000_000))
        }
        
        // Return error if configured
        if let error = mockResponse.error {
            throw error
        }
        
        return mockResponse.data
    }
    
    func isNetworkAvailable() -> Bool {
        return simulatedNetworkAvailable
    }
}

// MARK: - Supporting Types

/// Mock response configuration for testing
/// Why separate type: Clear structure for configuring test scenarios
struct MockResponse {
    let data: Data
    let delay: TimeInterval
    let error: Error?
    
    init(data: Data, delay: TimeInterval = 0, error: Error? = nil) {
        self.data = data
        self.delay = delay
        self.error = error
    }
    
    /// Convenience initializer for JSON responses
    /// Why JSON helper: Most API responses are JSON
    static func json(_ json: [String: Any], delay: TimeInterval = 0) -> MockResponse {
        let data = try! JSONSerialization.data(withJSONObject: json)
        return MockResponse(data: data, delay: delay)
    }
    
    /// Convenience initializer for error responses
    /// Why error helper: Simplifies testing error scenarios
    static func error(_ error: Error, delay: TimeInterval = 0) -> MockResponse {
        return MockResponse(data: Data(), delay: delay, error: error)
    }
}

/// Network-specific errors with detailed information
/// Why specific errors: Enables appropriate error handling and user messaging
enum NetworkError: LocalizedError, Equatable {
    case noConnection
    case timeout
    case hostUnreachable
    case invalidURL
    case invalidResponse
    case rateLimitExceeded
    case unauthorized
    case forbidden
    case notFound
    case serverError(Int)
    case httpError(Int)
    case cancelled
    case unknown(Error)
    
    var errorDescription: String? {
        switch self {
        case .noConnection:
            return "No internet connection available"
        case .timeout:
            return "Request timed out"
        case .hostUnreachable:
            return "Server is unreachable"
        case .invalidURL:
            return "Invalid URL"
        case .invalidResponse:
            return "Invalid response from server"
        case .rateLimitExceeded:
            return "Too many requests. Please try again later"
        case .unauthorized:
            return "Authentication required"
        case .forbidden:
            return "Access forbidden"
        case .notFound:
            return "Resource not found"
        case .serverError(let code):
            return "Server error (\(code))"
        case .httpError(let code):
            return "HTTP error (\(code))"
        case .cancelled:
            return "Request was cancelled"
        case .unknown(let error):
            return error.localizedDescription
        }
    }
    
    // MARK: - Equatable Implementation
    
    static func == (lhs: NetworkError, rhs: NetworkError) -> Bool {
        switch (lhs, rhs) {
        case (.noConnection, .noConnection),
             (.timeout, .timeout),
             (.hostUnreachable, .hostUnreachable),
             (.invalidURL, .invalidURL),
             (.invalidResponse, .invalidResponse),
             (.rateLimitExceeded, .rateLimitExceeded),
             (.unauthorized, .unauthorized),
             (.forbidden, .forbidden),
             (.notFound, .notFound),
             (.cancelled, .cancelled):
            return true
        case (.serverError(let lCode), .serverError(let rCode)),
             (.httpError(let lCode), .httpError(let rCode)):
            return lCode == rCode
        case (.unknown(let lError), .unknown(let rError)):
            return lError.localizedDescription == rError.localizedDescription
        default:
            return false
        }
    }
}

// MARK: - Network Provider Factory

/// Factory for creating network providers
/// Why factory: Centralizes provider creation and enables easy switching between implementations
enum NetworkProviderFactory {
    
    /// Create appropriate network provider based on configuration
    /// Why factory method: Enables runtime selection of provider implementation
    static func createNetworkProvider() -> NetworkProviderProtocol {
        #if DEBUG
        // In debug builds, allow overriding with mock provider
        if ProcessInfo.processInfo.environment["USE_MOCK_NETWORK"] == "true" {
            return MockNetworkProvider()
        }
        #endif
        
        return URLSessionNetworkProvider()
    }
    
    /// Create mock provider for testing
    /// Why separate method: Clear intent and easy test setup
    static func createMockProvider() -> MockNetworkProvider {
        return MockNetworkProvider()
    }
}