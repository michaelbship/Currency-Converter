import SwiftUI

/// Debug settings view for testing and logging configuration
/// Why debug settings: Allows users to enable verbose logging for support
struct DebugSettingsView: View {
    @State private var verboseLoggingEnabled = UserDefaults.standard.bool(forKey: "VerboseLoggingEnabled")
    @State private var showingLogUploadAlert = false
    @State private var isUploadingLogs = false
    @State private var uploadResult: String?
    
    @Environment(\.dismiss) private var dismiss
    
    private let logUploader = LogUploader()
    
    var body: some View {
        NavigationView {
            List {
                Section("Logging") {
                    Toggle("Verbose Logging", isOn: $verboseLoggingEnabled)
                        .onChange(of: verboseLoggingEnabled) { _, enabled in
                            AppLogger.shared.setVerboseLogging(enabled: enabled)
                            AppLogger.shared.info("Verbose logging toggled from debug settings", metadata: [
                                "enabled": AnyCodable(enabled)
                            ], event: "debug_verbose_logging_toggled")
                        }
                    
                    Text("Enable detailed logging for troubleshooting. This will increase battery usage and storage.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Section("Log Management") {
                    Button("Upload Logs") {
                        AppLogger.shared.logUserInteraction("upload_logs_requested", screen: "debug_settings")
                        showingLogUploadAlert = true
                    }
                    .disabled(isUploadingLogs)
                    
                    if isUploadingLogs {
                        HStack {
                            ProgressView()
                                .scaleEffect(0.8)
                            Text("Uploading logs...")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    if let result = uploadResult {
                        Text(result)
                            .font(.caption)
                            .foregroundColor(result.contains("success") ? .green : .red)
                    }
                    
                    logStatisticsView
                }
                
                #if DEBUG
                Section("Development") {
                    Button("Generate Test Logs") {
                        generateTestLogs()
                    }
                    
                    Button("Trigger Test Error") {
                        triggerTestError()
                    }
                }
                #endif
            }
            .navigationTitle("Debug Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .alert("Upload Logs", isPresented: $showingLogUploadAlert) {
                Button("Cancel", role: .cancel) { }
                Button("Upload") {
                    uploadLogs()
                }
            } message: {
                Text("This will upload your app logs to help with troubleshooting. No personal information will be included.")
            }
        }
    }
    
    private var logStatisticsView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Log Statistics")
                .font(.subheadline)
                .fontWeight(.semibold)
            
            let stats = logUploader.getUploadStatistics()
            
            HStack {
                Text("Pending Files:")
                Spacer()
                Text("\(stats["pending_files"]?.description ?? "0")")
                    .foregroundColor(.secondary)
            }
            
            HStack {
                Text("Total Size:")
                Spacer()
                let bytes = Int(stats["total_size_bytes"]?.description ?? "0") ?? 0
                Text(ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file))
                    .foregroundColor(.secondary)
            }
            
            HStack {
                Text("Network:")
                Spacer()
                let isAvailable = (stats["network_available"]?.description == "true")
                Text(isAvailable ? "Available" : "Unavailable")
                    .foregroundColor(isAvailable ? .green : .red)
            }
        }
        .font(.caption)
    }
    
    private func uploadLogs() {
        isUploadingLogs = true
        uploadResult = nil
        
        AppLogger.shared.info("Manual log upload initiated", event: "manual_log_upload_started")
        
        logUploader.forceUploadLogs { success in
            DispatchQueue.main.async {
                isUploadingLogs = false
                uploadResult = success ? "Upload successful" : "Upload failed"
                
                AppLogger.shared.info("Manual log upload completed", metadata: [
                    "success": AnyCodable(success)
                ], event: "manual_log_upload_completed")
            }
        }
    }
    
    #if DEBUG
    private func generateTestLogs() {
        AppLogger.shared.info("Generating test logs", event: "test_logs_generated")
        
        // Generate various types of test logs
        AppLogger.shared.trace("Test trace message", metadata: ["test_type": AnyCodable("trace")])
        AppLogger.shared.debug("Test debug message", metadata: ["test_type": AnyCodable("debug")])
        AppLogger.shared.info("Test info message", metadata: ["test_type": AnyCodable("info")])
        AppLogger.shared.notice("Test notice message", metadata: ["test_type": AnyCodable("notice")])
        AppLogger.shared.warning("Test warning message", metadata: ["test_type": AnyCodable("warning")])
        
        // Test user interaction logging
        AppLogger.shared.logUserInteraction("test_button_tap", screen: "debug_settings", metadata: [
            "test_data": AnyCodable("sample_value")
        ])
        
        // Test currency conversion logging
        AppLogger.shared.logCurrencyConversion(
            from: "USD",
            to: "EUR", 
            amount: 100.0,
            result: 85.0,
            duration: 0.05,
            metadata: ["test": AnyCodable(true)]
        )
        
        // Test performance logging
        AppLogger.shared.logPerformance("test_operation", duration: 0.123, metadata: [
            "test_performance": AnyCodable(true)
        ])
    }
    
    private func triggerTestError() {
        enum TestError: LocalizedError {
            case intentionalTestError
            
            var errorDescription: String? {
                return "This is an intentional test error for logging validation"
            }
        }
        
        AppLogger.shared.logError(TestError.intentionalTestError, context: "Debug test error", metadata: [
            "test_error": AnyCodable(true),
            "triggered_from": AnyCodable("debug_settings")
        ])
    }
    #endif
}

#Preview {
    DebugSettingsView()
}