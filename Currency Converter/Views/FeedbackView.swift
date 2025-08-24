import SwiftUI
import MessageUI

/// Feedback view for users to submit feedback via email
/// Why feedback: Essential for app improvement and user support
struct FeedbackView: View {
    @Environment(\.dismiss) private var dismiss
    
    @State private var subject = ""
    @State private var message = ""
    @State private var feedbackType = FeedbackType.general
    @State private var includeDeviceInfo = true
    @State private var showingMailComposer = false
    @State private var showingNoMailAlert = false
    
    enum FeedbackType: String, CaseIterable {
        case general = "General Feedback"
        case bug = "Bug Report"
        case feature = "Feature Request"
        case support = "Support Request"
        
        var emoji: String {
            switch self {
            case .general: return "💬"
            case .bug: return "🐛"
            case .feature: return "💡"
            case .support: return "🆘"
            }
        }
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    
                    // Header
                    VStack(alignment: .leading, spacing: 8) {
                        Text("We'd love to hear from you!")
                            .font(.title2)
                            .fontWeight(.bold)
                        
                        Text("Your feedback helps us improve the Currency Converter app.")
                            .font(.body)
                            .foregroundColor(.secondary)
                    }
                    
                    // Feedback type selection
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Feedback Type")
                            .font(.headline)
                        
                        LazyVGrid(columns: [
                            GridItem(.flexible()),
                            GridItem(.flexible())
                        ], spacing: 12) {
                            ForEach(FeedbackType.allCases, id: \.self) { type in
                                Button(action: {
                                    feedbackType = type
                                    updateSubjectForType(type)
                                }) {
                                    HStack {
                                        Text(type.emoji)
                                        Text(type.rawValue)
                                            .font(.caption)
                                            .fontWeight(.medium)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .padding(.horizontal, 12)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8)
                                            .fill(feedbackType == type ? ColorTheme.fromCurrencyAccent.opacity(0.2) : ColorTheme.tertiaryBackground)
                                            .stroke(feedbackType == type ? ColorTheme.fromCurrencyAccent : Color.clear, lineWidth: 1)
                                    )
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                    }
                    
                    // Subject field
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Subject")
                            .font(.headline)
                        
                        TextField("Brief description of your feedback", text: $subject)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                    }
                    
                    // Message field
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Message")
                            .font(.headline)
                        
                        TextEditor(text: $message)
                            .frame(minHeight: 120)
                            .padding(8)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                            )
                    }
                    
                    // Options
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Options")
                            .font(.headline)
                        
                        Toggle("Include device information", isOn: $includeDeviceInfo)
                        
                        if includeDeviceInfo {
                            Text("This helps us debug issues specific to your device")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    // Send button
                    Button(action: {
                        sendFeedback()
                    }) {
                        HStack {
                            Image(systemName: "paperplane.fill")
                            Text("Send Feedback")
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(ColorTheme.primaryAction)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                    }
                    .disabled(subject.isEmpty || message.isEmpty)
                    
                    Spacer()
                }
                .padding()
            }
            .navigationTitle("Feedback")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
        .sheet(isPresented: $showingMailComposer) {
            MailComposerView(
                subject: subject,
                messageBody: buildEmailBody(),
                toRecipients: ["feedback@currencyconverter.app"], // Replace with your email
                onResult: { result in
                    handleMailResult(result)
                }
            )
        }
        .alert("Email Not Available", isPresented: $showingNoMailAlert) {
            Button("OK") { }
        } message: {
            Text("Please set up an email account in Settings to send feedback.")
        }
        .onAppear {
            AppLogger.shared.logUserInteraction("feedback_opened", screen: "feedback")
        }
    }
    
    private func updateSubjectForType(_ type: FeedbackType) {
        if subject.isEmpty {
            subject = type.rawValue
        }
    }
    
    private func sendFeedback() {
        AppLogger.shared.logUserInteraction("feedback_send_attempted", screen: "feedback", metadata: [
            "feedback_type": AnyCodable(feedbackType.rawValue),
            "has_subject": AnyCodable(!subject.isEmpty),
            "has_message": AnyCodable(!message.isEmpty),
            "include_device_info": AnyCodable(includeDeviceInfo)
        ])
        
        if MFMailComposeViewController.canSendMail() {
            showingMailComposer = true
        } else {
            showingNoMailAlert = true
        }
    }
    
    private func buildEmailBody() -> String {
        var body = message + "\n\n"
        
        if includeDeviceInfo {
            body += "--- Device Information ---\n"
            body += "App Version: \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Unknown")\n"
            body += "Build: \(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "Unknown")\n"
            body += "Device: \(UIDevice.current.model)\n"
            body += "OS Version: \(UIDevice.current.systemName) \(UIDevice.current.systemVersion)\n"
            
            let context = LogContext.shared
            if let deviceModel = context.deviceInfo["model"]?.description {
                body += "Device Model: \(deviceModel)\n"
            }
            
            body += "Session ID: \(context.sessionId)\n"
        }
        
        return body
    }
    
    private func handleMailResult(_ result: MFMailComposeResult) {
        let resultString: String
        switch result {
        case .cancelled:
            resultString = "cancelled"
        case .saved:
            resultString = "saved"
        case .sent:
            resultString = "sent"
        case .failed:
            resultString = "failed"
        @unknown default:
            resultString = "unknown"
        }
        
        AppLogger.shared.logUserInteraction("feedback_mail_result", screen: "feedback", metadata: [
            "result": AnyCodable(resultString)
        ])
        
        if result == .sent {
            dismiss()
        }
    }
}

/// Mail composer wrapper for SwiftUI
/// Why wrapper: Enables native iOS mail composition in SwiftUI
struct MailComposerView: UIViewControllerRepresentable {
    let subject: String
    let messageBody: String
    let toRecipients: [String]
    let onResult: (MFMailComposeResult) -> Void
    
    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let composer = MFMailComposeViewController()
        composer.mailComposeDelegate = context.coordinator
        composer.setSubject(subject)
        composer.setMessageBody(messageBody, isHTML: false)
        composer.setToRecipients(toRecipients)
        return composer
    }
    
    func updateUIViewController(_ uiViewController: MFMailComposeViewController, context: Context) {
        // No updates needed
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(onResult: onResult)
    }
    
    class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        let onResult: (MFMailComposeResult) -> Void
        
        init(onResult: @escaping (MFMailComposeResult) -> Void) {
            self.onResult = onResult
        }
        
        func mailComposeController(_ controller: MFMailComposeViewController, didFinishWith result: MFMailComposeResult, error: Error?) {
            controller.dismiss(animated: true)
            onResult(result)
        }
    }
}

#Preview {
    FeedbackView()
}