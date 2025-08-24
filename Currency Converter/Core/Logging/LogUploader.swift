import Foundation
import Network
import UIKit

/// Service for uploading log files to a remote endpoint
/// Why upload: Enables remote log analysis and crash investigation
final class LogUploader {
    
    // MARK: - Configuration
    
    /// Upload endpoint URL
    /// Why configurable: Different environments use different endpoints
    private var uploadEndpoint: URL?
    
    /// API key for authentication
    /// Why authentication: Prevents unauthorized log submissions
    private var apiKey: String?
    
    /// Maximum retry attempts
    /// Why retries: Network issues are common on mobile devices
    private let maxRetryAttempts = 3
    
    /// Retry delay (exponential backoff)
    /// Why exponential backoff: Prevents overwhelming the server during outages
    private let baseRetryDelay: TimeInterval = 2.0
    
    // MARK: - Private Properties
    
    /// Network path monitor for connectivity checking
    /// Why monitoring: Only upload when network is available
    private let pathMonitor = NWPathMonitor()
    
    /// Queue for network operations
    /// Why background queue: Prevents blocking UI during uploads
    private let uploadQueue = DispatchQueue(label: "com.currencyconverter.logupload", qos: .utility)
    
    /// URLSession for uploads
    /// Why custom session: Specific configuration for log uploads
    private lazy var urlSession: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30.0
        config.timeoutIntervalForResource = 120.0
        config.allowsCellularAccess = false // Only upload on Wi-Fi by default
        return URLSession(configuration: config)
    }()
    
    /// Current network status
    private var isNetworkAvailable = false
    
    /// Pending uploads queue
    /// Why queue: Retry failed uploads when network becomes available
    private var pendingUploads: [LogUploadTask] = []
    
    // MARK: - Initialization
    
    init() {
        setupNetworkMonitoring()
    }
    
    deinit {
        pathMonitor.cancel()
    }
    
    // MARK: - Configuration Methods
    
    /// Configure upload endpoint and credentials
    /// Why configuration: Allows runtime setup of upload destination
    func configure(endpoint: String, apiKey: String) {
        self.uploadEndpoint = URL(string: endpoint)
        self.apiKey = apiKey
        
        AppLogger.shared.info("Log uploader configured", metadata: [
            "endpoint": AnyCodable(endpoint),
            "has_api_key": AnyCodable(!apiKey.isEmpty)
        ], event: "log_uploader_configured")
    }
    
    /// Enable or disable cellular uploads
    /// Why configurable: Respects user data plan preferences
    func setCellularUploadsEnabled(_ enabled: Bool) {
        urlSession.configuration.allowsCellularAccess = enabled
        AppLogger.shared.info("Cellular uploads \(enabled ? "enabled" : "disabled")", event: "cellular_upload_config")
    }
    
    // MARK: - Upload Methods
    
    /// Upload all available log files
    /// Why batch upload: More efficient than individual file uploads
    func uploadLogs() {
        uploadQueue.async { [weak self] in
            self?.performLogUpload()
        }
    }
    
    /// Upload logs if conditions are met (Wi-Fi, battery, etc.)
    /// Why conditional: Respects device resources and user preferences
    func uploadLogsIfAppropriate() {
        guard shouldUploadNow() else {
            AppLogger.shared.debug("Skipping log upload - conditions not met", event: "log_upload_skipped")
            return
        }
        
        uploadLogs()
    }
    
    /// Force upload logs regardless of conditions (for user-requested upload)
    /// Why force upload: Support scenarios where user explicitly requests log sharing
    func forceUploadLogs(completion: @escaping (Bool) -> Void) {
        // Temporarily allow cellular if needed
        let originalCellularSetting = urlSession.configuration.allowsCellularAccess
        urlSession.configuration.allowsCellularAccess = true
        
        uploadQueue.async { [weak self] in
            self?.performLogUpload { success in
                // Restore original setting
                self?.urlSession.configuration.allowsCellularAccess = originalCellularSetting
                
                DispatchQueue.main.async {
                    completion(success)
                }
            }
        }
    }
    
    // MARK: - Private Methods
    
    /// Setup network connectivity monitoring
    /// Why monitoring: Upload behavior depends on network availability
    private func setupNetworkMonitoring() {
        pathMonitor.pathUpdateHandler = { [weak self] path in
            self?.isNetworkAvailable = path.status == .satisfied
            
            if path.status == .satisfied {
                // Network became available, try pending uploads
                self?.processPendingUploads()
            }
        }
        
        pathMonitor.start(queue: uploadQueue)
    }
    
    /// Check if logs should be uploaded now
    /// Why conditions: Respects battery, network, and user preferences
    private func shouldUploadNow() -> Bool {
        // Check network availability
        guard isNetworkAvailable else {
            return false
        }
        
        // Check if on Wi-Fi (unless cellular is explicitly enabled)
        if !urlSession.configuration.allowsCellularAccess {
            // Would need to check Wi-Fi specifically, simplified for now
            // In production, use NWPathMonitor to check interface type
        }
        
        // Check battery level (don't upload if battery is very low)
        if UIDevice.current.batteryLevel < 0.2 {
            return false
        }
        
        // Check if app is backgrounded (prefer background uploads)
        let appState = UIApplication.shared.applicationState
        if appState == .active {
            // Don't upload while user is actively using the app
            return false
        }
        
        return true
    }
    
    /// Perform the actual log upload
    /// Why separate method: Allows both conditional and forced uploads
    private func performLogUpload(completion: ((Bool) -> Void)? = nil) {
        guard let endpoint = uploadEndpoint, let apiKey = apiKey else {
            AppLogger.shared.warning("Log upload not configured", event: "log_upload_not_configured")
            completion?(false)
            return
        }
        
        let logFiles = getLogFiles()
        guard !logFiles.isEmpty else {
            AppLogger.shared.debug("No log files to upload", event: "no_logs_to_upload")
            completion?(true)
            return
        }
        
        AppLogger.shared.info("Starting log upload", metadata: [
            "file_count": AnyCodable(logFiles.count),
            "endpoint": AnyCodable(endpoint.absoluteString)
        ], event: "log_upload_started")
        
        let uploadGroup = DispatchGroup()
        var allUploadsSuccessful = true
        
        for logFile in logFiles {
            uploadGroup.enter()
            
            uploadLogFile(logFile, to: endpoint, apiKey: apiKey) { success in
                if !success {
                    allUploadsSuccessful = false
                }
                uploadGroup.leave()
            }
        }
        
        uploadGroup.notify(queue: uploadQueue) {
            AppLogger.shared.info("Log upload completed", metadata: [
                "successful": AnyCodable(allUploadsSuccessful)
            ], event: "log_upload_completed")
            
            completion?(allUploadsSuccessful)
        }
    }
    
    /// Upload a single log file
    /// Why individual: Allows retry of specific failed uploads
    private func uploadLogFile(_ fileURL: URL, to endpoint: URL, apiKey: String, completion: @escaping (Bool) -> Void) {
        do {
            let logData = try Data(contentsOf: fileURL)
            let compressedData = try compressLogData(logData)
            
            let request = createUploadRequest(endpoint: endpoint, apiKey: apiKey, fileName: fileURL.lastPathComponent, data: compressedData)
            
            let task = urlSession.dataTask(with: request) { [weak self] data, response, error in
                self?.handleUploadResponse(
                    fileURL: fileURL,
                    data: data,
                    response: response,
                    error: error,
                    completion: completion
                )
            }
            
            task.resume()
            
        } catch {
            AppLogger.shared.logError(error, context: "Failed to prepare log file for upload", metadata: [
                "file": AnyCodable(fileURL.lastPathComponent)
            ])
            completion(false)
        }
    }
    
    /// Compress log data for efficient upload
    /// Why compression: JSON logs compress well (60-80% reduction)
    private func compressLogData(_ data: Data) throws -> Data {
        // Use built-in compression
        return try (data as NSData).compressed(using: .lzfse) as Data
    }
    
    /// Create HTTP request for log upload
    /// Why separate method: Consistent request format and headers
    private func createUploadRequest(endpoint: URL, apiKey: String, fileName: String, data: Data) -> URLRequest {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue(fileName, forHTTPHeaderField: "X-Log-File-Name")
        request.setValue("lzfse", forHTTPHeaderField: "Content-Encoding")
        request.setValue("\(data.count)", forHTTPHeaderField: "Content-Length")
        
        // Add device and app information as headers
        let context = LogContext.shared
        request.setValue(context.sessionId, forHTTPHeaderField: "X-Session-ID")
        if let deviceModel = context.deviceInfo["model"]?.description {
            request.setValue(deviceModel, forHTTPHeaderField: "X-Device-Model")
        }
        if let appVersion = context.appInfo["version"]?.description {
            request.setValue(appVersion, forHTTPHeaderField: "X-App-Version")
        }
        
        request.httpBody = data
        return request
    }
    
    /// Handle upload response
    /// Why separate method: Centralizes response handling and retry logic
    private func handleUploadResponse(fileURL: URL, data: Data?, response: URLResponse?, error: Error?, completion: @escaping (Bool) -> Void) {
        
        if let error = error {
            AppLogger.shared.logError(error, context: "Log upload network error", metadata: [
                "file": AnyCodable(fileURL.lastPathComponent)
            ])
            
            // Add to retry queue
            addToPendingUploads(fileURL)
            completion(false)
            return
        }
        
        guard let httpResponse = response as? HTTPURLResponse else {
            AppLogger.shared.error("Invalid response from log upload", metadata: [
                "file": AnyCodable(fileURL.lastPathComponent)
            ], event: "log_upload_invalid_response")
            completion(false)
            return
        }
        
        let success = (200...299).contains(httpResponse.statusCode)
        
        if success {
            AppLogger.shared.info("Log file uploaded successfully", metadata: [
                "file": AnyCodable(fileURL.lastPathComponent),
                "status_code": AnyCodable(httpResponse.statusCode)
            ], event: "log_file_uploaded")
            
            // Delete uploaded file
            try? FileManager.default.removeItem(at: fileURL)
        } else {
            AppLogger.shared.warning("Log upload failed", metadata: [
                "file": AnyCodable(fileURL.lastPathComponent),
                "status_code": AnyCodable(httpResponse.statusCode)
            ], event: "log_upload_failed")
            
            // Add to retry queue for non-permanent failures
            if httpResponse.statusCode < 400 || httpResponse.statusCode >= 500 {
                addToPendingUploads(fileURL)
            }
        }
        
        completion(success)
    }
    
    /// Add failed upload to pending queue for retry
    /// Why retry queue: Network issues are temporary on mobile
    private func addToPendingUploads(_ fileURL: URL) {
        let task = LogUploadTask(fileURL: fileURL, attemptCount: 1)
        pendingUploads.append(task)
    }
    
    /// Process pending uploads when network becomes available
    /// Why process pending: Ensures logs eventually get uploaded
    private func processPendingUploads() {
        guard !pendingUploads.isEmpty else { return }
        
        AppLogger.shared.info("Processing pending log uploads", metadata: [
            "pending_count": AnyCodable(pendingUploads.count)
        ], event: "processing_pending_uploads")
        
        let uploads = pendingUploads
        pendingUploads.removeAll()
        
        for upload in uploads {
            if upload.attemptCount < maxRetryAttempts {
                retryUpload(upload)
            } else {
                AppLogger.shared.warning("Giving up on log upload after max retries", metadata: [
                    "file": AnyCodable(upload.fileURL.lastPathComponent),
                    "attempts": AnyCodable(upload.attemptCount)
                ], event: "log_upload_abandoned")
            }
        }
    }
    
    /// Retry a failed upload with exponential backoff
    /// Why exponential backoff: Prevents overwhelming servers during recovery
    private func retryUpload(_ task: LogUploadTask) {
        let delay = baseRetryDelay * pow(2.0, Double(task.attemptCount - 1))
        
        uploadQueue.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self = self, let endpoint = self.uploadEndpoint, let apiKey = self.apiKey else {
                return
            }
            
            task.attemptCount += 1
            
            self.uploadLogFile(task.fileURL, to: endpoint, apiKey: apiKey) { success in
                if !success && task.attemptCount < self.maxRetryAttempts {
                    self.pendingUploads.append(task)
                }
            }
        }
    }
    
    /// Get all available log files
    /// Why enumerate: Upload all available logs for complete analysis
    private func getLogFiles() -> [URL] {
        guard let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            return []
        }
        
        let logsDirectory = documentsDirectory.appendingPathComponent("Logs")
        
        do {
            let logFiles = try FileManager.default.contentsOfDirectory(
                at: logsDirectory,
                includingPropertiesForKeys: [.fileSizeKey, .creationDateKey],
                options: [.skipsHiddenFiles]
            )
            
            // Filter for .log files only
            return logFiles.filter { $0.pathExtension == "log" }
        } catch {
            AppLogger.shared.logError(error, context: "Failed to enumerate log files")
            return []
        }
    }
}

// MARK: - Supporting Types

/// Represents a pending log upload task
/// Why task tracking: Enables retry logic with attempt counting
private class LogUploadTask {
    let fileURL: URL
    var attemptCount: Int
    
    init(fileURL: URL, attemptCount: Int = 0) {
        self.fileURL = fileURL
        self.attemptCount = attemptCount
    }
}

// MARK: - Public Extensions

extension LogUploader {
    /// Get current upload statistics
    /// Why statistics: Helps monitor upload health and debug issues
    func getUploadStatistics() -> [String: AnyCodable] {
        let logFiles = getLogFiles()
        let totalSize = logFiles.reduce(0) { total, url in
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
            return total + size
        }
        
        return [
            "pending_files": AnyCodable(logFiles.count),
            "pending_uploads": AnyCodable(pendingUploads.count),
            "total_size_bytes": AnyCodable(totalSize),
            "network_available": AnyCodable(isNetworkAvailable)
        ]
    }
}