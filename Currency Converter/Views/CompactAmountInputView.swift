import SwiftUI
import UIKit


struct CompactAmountInputView: View {
    @Binding var text: String
    let currency: String
    @Binding var isEditing: Bool
    let onTextChange: (String) -> Void
    let onEditingEnd: (() -> Void)?
    
    @FocusState private var isFocused: Bool
    @Environment(\.colorScheme) private var colorScheme
    @State private var selection: TextSelection?
    
    init(text: Binding<String>, currency: String, isEditing: Binding<Bool>, onTextChange: @escaping (String) -> Void, onEditingEnd: (() -> Void)? = nil) {
        self._text = text
        self.currency = currency
        self._isEditing = isEditing
        self.onTextChange = onTextChange
        self.onEditingEnd = onEditingEnd
    }
    
    private var currencyInfo: CurrencyInfo {
        CurrencyInfo.currencyInfo(for: currency)
    }
    
    private func isZeroValue(_ input: String) -> Bool {
        // Check if the input represents a zero value (0, 0.0, 0.00, etc.)
        let cleanInput = input.replacingOccurrences(of: ",", with: "")
        if let number = Double(cleanInput) {
            return number == 0.0
        }
        return false
    }
    
    
    private func moveCursorLeft() {
        guard isFocused && !text.isEmpty else { return }
        
        // Get current cursor position using correct iOS 17+ TextSelection API
        let currentIndex = getCurrentCursorPosition()
        
        if currentIndex > text.startIndex {
            let newIndex = text.index(before: currentIndex)
            selection = TextSelection(insertionPoint: newIndex)
        }
    }
    
    private func moveCursorRight() {
        guard isFocused && !text.isEmpty else { return }
        
        // Get current cursor position using correct iOS 17+ TextSelection API
        let currentIndex = getCurrentCursorPosition()
        
        if currentIndex < text.endIndex {
            let newIndex = text.index(after: currentIndex)
            selection = TextSelection(insertionPoint: newIndex)
        }
    }
    
    private func clearField() {
        text = ""
        selection = nil
        onTextChange(text)
    }
    
    private func finishEditing() {
        isFocused = false
        isEditing = false
        if text.isEmpty {
            text = "0"
        }
        onEditingEnd?()
    }
    
    private func getCurrentCursorPosition(oldText: String? = nil) -> String.Index {
        let textToUse = oldText ?? text
        guard let currentSelection = selection else { return textToUse.endIndex }
        
        switch currentSelection.indices {
        case .selection(let range):
            return range.lowerBound
        case .multiSelection(let rangeSet):
            return rangeSet.ranges.first?.lowerBound ?? textToUse.startIndex
        @unknown default:
            return textToUse.startIndex
        }
    }
    
    private func formatWithCommas(_ input: String) -> String {
        // Why format with commas: Improves readability for large numbers (1,000,000 vs 1000000)
        // Critical for currency apps where users enter large amounts
        
        // Why remove existing commas: User might paste "1,000" or type commas manually
        let cleanInput = input.replacingOccurrences(of: ",", with: "")
        
        // Why split by decimal: Need to format integer part differently from decimal part
        // (commas only go in integer part: "1,000.50" not "1,000.5,0")
        let parts = cleanInput.components(separatedBy: ".")
        guard let integerPart = parts.first, !integerPart.isEmpty else {
            return input
        }
        
        // Why validate integer: Only format if it's actually a number
        guard let _ = Int(integerPart) else {
            return input
        }
        
        // Why use NumberFormatter: Handles comma placement rules correctly
        // (every 3 digits from right: 1234567 -> 1,234,567)
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = ","
        
        guard let number = Int(integerPart),
              let formattedInteger = formatter.string(from: NSNumber(value: number)) else {
            return input
        }
        
        // Why recombine carefully: Preserve decimal part and decimal point
        if parts.count > 1 {
            let decimalPart = parts[1]
            return "\(formattedInteger).\(decimalPart)"
        } else if cleanInput.hasSuffix(".") {
            // Why preserve trailing dot: User is typing "1000." to enter "1000.50"
            return "\(formattedInteger)."
        } else {
            return formattedInteger
        }
    }
    
    
    var body: some View {
        HStack(spacing: 4) {
            Text(currencyInfo.symbol)
                .font(.body)
                .fontWeight(.medium)
                .foregroundColor(.secondary)
            
            TextField("0", text: $text, selection: $selection)
                .keyboardType(.decimalPad)
                .font(.system(size: 18, weight: .semibold, design: .default))
                .multilineTextAlignment(.trailing)
                .focused($isFocused)
                .onTapGesture {
                    if !isEditing {
                        // Clear zero values for better UX (iOS-native behavior)
                        if isZeroValue(text) {
                            text = ""
                            selection = nil
                        }
                        isEditing = true
                    }
                }
                .onChange(of: text) {
                    // Format the text with commas and preserve cursor position
                    let oldText = text
                    var oldCursorPos: String.Index? = nil
                    if selection != nil {
                        oldCursorPos = getCurrentCursorPosition(oldText: oldText)
                    }
                    
                    let formattedText = formatWithCommas(text)
                    if formattedText != text {
                        // Calculate new cursor position accounting for added/removed commas
                        text = formattedText
                        // Maintain cursor position during formatting
                        // For now, keep cursor at end when formatting to avoid complexity
                        if let oldPos = oldCursorPos {
                            let offset = oldText.distance(from: oldText.startIndex, to: oldPos)
                            let newOffset = min(offset, formattedText.count)
                            if newOffset < formattedText.count {
                                let newPos = formattedText.index(formattedText.startIndex, offsetBy: newOffset)
                                selection = TextSelection(insertionPoint: newPos)
                            } else {
                                selection = TextSelection(insertionPoint: formattedText.endIndex)
                            }
                        }
                    }
                    onTextChange(text)
                }
                .onChange(of: isFocused) {
                    isEditing = isFocused
                    if !isFocused {
                        if text.isEmpty {
                            text = "0"
                        }
                        // Auto-save when editing ends
                        onEditingEnd?()
                    }
                }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(ColorTheme.inputBackground)
                .stroke(isFocused ? ColorTheme.fromCurrencyAccent : ColorTheme.inputBorder, lineWidth: 1.5)
        )
        .animation(.easeInOut(duration: 0.2), value: isFocused)
        .toolbar {
            // Only show toolbar when THIS specific field is focused
            if isFocused {
                ToolbarItemGroup(placement: .keyboard) {
                    // Clear button
                    Button("Clear") {
                        clearField()
                    }
                    
                    Spacer()
                    
                    // iOS 17+ Cursor navigation buttons
                    HStack(spacing: 20) {
                        Button(action: moveCursorLeft) {
                            Image(systemName: "chevron.left")
                                .font(.body)
                                .foregroundColor(.primary)
                                .frame(width: 44, height: 32)
                                .background(Color.white)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                                .shadow(color: .black.opacity(0.2), radius: 1, x: 0, y: 1)
                        }
                        .disabled(text.isEmpty || selection == nil)
                        
                        Button(action: moveCursorRight) {
                            Image(systemName: "chevron.right")
                                .font(.body)
                                .foregroundColor(.primary)
                                .frame(width: 44, height: 32)
                                .background(Color.white)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                                .shadow(color: .black.opacity(0.2), radius: 1, x: 0, y: 1)
                        }
                        .disabled(text.isEmpty || selection == nil)
                    }
                    
                    Spacer()
                    
                    // Done button
                    Button("Done") {
                        finishEditing()
                    }
                }
            }
        }
    }
}

#Preview {
    @Previewable @State var text = "1000.50"
    @Previewable @State var isEditing = false
    
    return CompactAmountInputView(
        text: $text,
        currency: "USD",
        isEditing: $isEditing,
        onTextChange: { _ in },
        onEditingEnd: nil
    )
    .padding()
}