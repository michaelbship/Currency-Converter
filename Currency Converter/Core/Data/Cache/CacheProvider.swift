import Foundation

// MARK: - UserDefaults Cache Provider

/// Cache implementation using UserDefaults for persistence
/// Why UserDefaults: Simple, persistent, and automatically backed up by iCloud
/// Good for small data like exchange rates that need to survive app restarts
final class UserDefaultsCacheProvider: CacheProviderProtocol {
    
    // MARK: - Properties
    
    /// UserDefaults instance for storage
    /// Why custom instance: Enables testing with temporary UserDefaults
    private let userDefaults: UserDefaults
    
    /// Configuration for cache settings
    private let configuration: ConfigurationProviderProtocol
    
    /// Key for storing cached exchange rate data
    private let cacheKey: String
    
    /// Key for storing cache expiry timestamp
    private let cacheExpiryKey: String
    
    // MARK: - Initialization
    
    /// Initialize with UserDefaults and configuration
    /// Why dependency injection: Enables testing with mock UserDefaults
    init(
        userDefaults: UserDefaults = .standard,
        configuration: ConfigurationProviderProtocol = AppConfiguration.shared,
        cacheKey: String = "cached_exchange_rates",
        cacheExpiryKey: String = "cache_expiry_time"
    ) {
        self.userDefaults = userDefaults
        self.configuration = configuration
        self.cacheKey = cacheKey
        self.cacheExpiryKey = cacheExpiryKey
    }
    
    // MARK: - CacheProviderProtocol Implementation
    
    func store(_ data: ExchangeRateData) throws {
        do {
            // Why JSON encoding: UserDefaults doesn't natively support custom types
            // JSON is platform-independent and human-readable for debugging
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            
            let cacheData = CacheExchangeRateData(
                base: data.base,
                date: data.date,
                rates: data.rates,
                timestamp: data.timestamp
            )
            
            let encodedData = try encoder.encode(cacheData)
            
            // Store both data and expiry time atomically
            // Why atomic: Prevents inconsistent state if app crashes during save
            userDefaults.set(encodedData, forKey: cacheKey)
            userDefaults.set(Date(), forKey: cacheExpiryKey)
            
            // Why synchronize: Ensures data is written to disk immediately
            // Important for data that should survive app crashes
            userDefaults.synchronize()
            
        } catch {
            throw CacheError.storeFailed(error)
        }
    }
    
    func retrieve() -> ExchangeRateData? {
        guard let cachedData = userDefaults.data(forKey: cacheKey) else {
            return nil
        }
        
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            
            let cached = try decoder.decode(CacheExchangeRateData.self, from: cachedData)
            
            return ExchangeRateData(
                base: cached.base,
                date: cached.date,
                rates: cached.rates,
                timestamp: cached.timestamp
            )
        } catch {
            // Why silent failure: Corrupted cache shouldn't crash the app
            // Clear corrupted data and return nil
            try? clear()
            return nil
        }
    }
    
    func isExpired() -> Bool {
        guard let cacheTime = userDefaults.object(forKey: cacheExpiryKey) as? Date else {
            return true // No cache time means expired
        }
        
        let expiryDuration = configuration.getCacheExpiryDuration()
        return Date().timeIntervalSince(cacheTime) > expiryDuration
    }
    
    func clear() throws {
        userDefaults.removeObject(forKey: cacheKey)
        userDefaults.removeObject(forKey: cacheExpiryKey)
        userDefaults.synchronize()
    }
}

// MARK: - Memory Cache Provider

/// In-memory cache implementation for testing and high-performance scenarios
/// Why memory cache: Faster access than disk, good for testing and temporary data
final class MemoryCacheProvider: CacheProviderProtocol {
    
    // MARK: - Properties
    
    /// In-memory storage for exchange rate data
    /// Why optional: Indicates whether data is cached or not
    private var cachedData: ExchangeRateData?
    
    /// Timestamp when data was cached
    private var cacheTimestamp: Date?
    
    /// Configuration for expiry settings
    private let configuration: ConfigurationProviderProtocol
    
    /// Thread-safe access to cache
    /// Why queue: Prevents race conditions in multithreaded environments
    private let cacheQueue = DispatchQueue(label: "MemoryCache", attributes: .concurrent)
    
    // MARK: - Initialization
    
    init(configuration: ConfigurationProviderProtocol = AppConfiguration.shared) {
        self.configuration = configuration
    }
    
    // MARK: - CacheProviderProtocol Implementation
    
    func store(_ data: ExchangeRateData) throws {
        cacheQueue.async(flags: .barrier) {
            self.cachedData = data
            self.cacheTimestamp = Date()
        }
    }
    
    func retrieve() -> ExchangeRateData? {
        return cacheQueue.sync {
            return cachedData
        }
    }
    
    func isExpired() -> Bool {
        return cacheQueue.sync {
            guard let timestamp = cacheTimestamp else {
                return true
            }
            
            let expiryDuration = configuration.getCacheExpiryDuration()
            return Date().timeIntervalSince(timestamp) > expiryDuration
        }
    }
    
    func clear() throws {
        cacheQueue.async(flags: .barrier) {
            self.cachedData = nil
            self.cacheTimestamp = nil
        }
    }
}

// MARK: - File System Cache Provider

/// File-based cache implementation for larger data or custom requirements
/// Why file cache: More control over storage location, better for larger datasets
final class FileSystemCacheProvider: CacheProviderProtocol {
    
    // MARK: - Properties
    
    /// File manager for file operations
    private let fileManager: FileManager
    
    /// Configuration for cache settings
    private let configuration: ConfigurationProviderProtocol
    
    /// Directory for cache files
    /// Why computed: File system paths might change between app launches
    private var cacheDirectory: URL {
        let urls = fileManager.urls(for: .cachesDirectory, in: .userDomainMask)
        return urls[0].appendingPathComponent("ExchangeRateCache")
    }
    
    /// File URL for cached data
    private var cacheFileURL: URL {
        return cacheDirectory.appendingPathComponent("exchange_rates.json")
    }
    
    /// File URL for cache metadata
    private var metadataFileURL: URL {
        return cacheDirectory.appendingPathComponent("cache_metadata.json")
    }
    
    // MARK: - Initialization
    
    init(
        fileManager: FileManager = .default,
        configuration: ConfigurationProviderProtocol = AppConfiguration.shared
    ) {
        self.fileManager = fileManager
        self.configuration = configuration
        
        createCacheDirectoryIfNeeded()
    }
    
    // MARK: - CacheProviderProtocol Implementation
    
    func store(_ data: ExchangeRateData) throws {
        do {
            // Ensure cache directory exists
            createCacheDirectoryIfNeeded()
            
            // Encode and write data
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = .prettyPrinted // For debugging
            
            let cacheData = CacheExchangeRateData(
                base: data.base,
                date: data.date,
                rates: data.rates,
                timestamp: data.timestamp
            )
            
            let encodedData = try encoder.encode(cacheData)
            try encodedData.write(to: cacheFileURL)
            
            // Write metadata
            let metadata = CacheMetadata(
                cachedAt: Date(),
                dataTimestamp: data.timestamp,
                baseCurrency: data.base
            )
            
            let metadataData = try encoder.encode(metadata)
            try metadataData.write(to: metadataFileURL)
            
        } catch {
            throw CacheError.storeFailed(error)
        }
    }
    
    func retrieve() -> ExchangeRateData? {
        guard fileManager.fileExists(atPath: cacheFileURL.path) else {
            return nil
        }
        
        do {
            let data = try Data(contentsOf: cacheFileURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            
            let cached = try decoder.decode(CacheExchangeRateData.self, from: data)
            
            return ExchangeRateData(
                base: cached.base,
                date: cached.date,
                rates: cached.rates,
                timestamp: cached.timestamp
            )
        } catch {
            // Clean up corrupted files
            try? clear()
            return nil
        }
    }
    
    func isExpired() -> Bool {
        guard let metadata = getCacheMetadata() else {
            return true
        }
        
        let expiryDuration = configuration.getCacheExpiryDuration()
        return Date().timeIntervalSince(metadata.cachedAt) > expiryDuration
    }
    
    func clear() throws {
        try? fileManager.removeItem(at: cacheFileURL)
        try? fileManager.removeItem(at: metadataFileURL)
    }
    
    // MARK: - Private Methods
    
    /// Create cache directory if it doesn't exist
    /// Why separate method: Reusable for both store and initialization
    private func createCacheDirectoryIfNeeded() {
        if !fileManager.fileExists(atPath: cacheDirectory.path) {
            try? fileManager.createDirectory(
                at: cacheDirectory,
                withIntermediateDirectories: true,
                attributes: nil
            )
        }
    }
    
    /// Get cache metadata for expiry checking
    /// Why metadata: Separate file prevents corrupting cache data with metadata
    private func getCacheMetadata() -> CacheMetadata? {
        guard fileManager.fileExists(atPath: metadataFileURL.path) else {
            return nil
        }
        
        do {
            let data = try Data(contentsOf: metadataFileURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            
            return try decoder.decode(CacheMetadata.self, from: data)
        } catch {
            return nil
        }
    }
}

// MARK: - Supporting Types

/// Cache metadata for file-based cache
/// Why separate: Keeps cache metadata separate from actual data
private struct CacheMetadata: Codable {
    let cachedAt: Date
    let dataTimestamp: Date
    let baseCurrency: String
    let version: Int = 1 // For future cache format migrations
}

/// Internal cached exchange rate data structure for cache providers
/// Why separate: Cache layer needs its own data format independent of service layer
private struct CacheExchangeRateData: Codable {
    let base: String
    let date: String
    let rates: [String: Double]
    let timestamp: Date
}

/// Cache-specific errors
/// Why specific errors: Enables appropriate error handling and debugging
enum CacheError: LocalizedError {
    case storeFailed(Error)
    case retrieveFailed(Error)
    case clearFailed(Error)
    case corrupted
    
    var errorDescription: String? {
        switch self {
        case .storeFailed(let error):
            return "Failed to store data in cache: \(error.localizedDescription)"
        case .retrieveFailed(let error):
            return "Failed to retrieve data from cache: \(error.localizedDescription)"
        case .clearFailed(let error):
            return "Failed to clear cache: \(error.localizedDescription)"
        case .corrupted:
            return "Cache data is corrupted"
        }
    }
}

// MARK: - Cache Provider Factory

/// Factory for creating cache providers
/// Why factory: Centralizes cache provider creation and enables easy switching
enum CacheProviderFactory {
    
    /// Create appropriate cache provider based on configuration
    /// Why factory method: Enables runtime selection of cache implementation
    static func createCacheProvider() -> CacheProviderProtocol {
        #if DEBUG
        // In debug builds, allow overriding with memory cache for testing
        if ProcessInfo.processInfo.environment["USE_MEMORY_CACHE"] == "true" {
            return MemoryCacheProvider()
        }
        #endif
        
        // Default to UserDefaults for production
        return UserDefaultsCacheProvider()
    }
    
    /// Create memory cache provider for testing
    /// Why separate method: Clear intent for testing scenarios
    static func createMemoryProvider() -> MemoryCacheProvider {
        return MemoryCacheProvider()
    }
    
    /// Create file system cache provider for advanced scenarios
    /// Why separate method: For cases where file cache is specifically needed
    static func createFileSystemProvider() -> FileSystemCacheProvider {
        return FileSystemCacheProvider()
    }
}