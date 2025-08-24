import SwiftUI

struct AmountInputView: View {
    @Binding var text: String
    let currency: String
    @Binding var isEditing: Bool
    let onTextChange: (String) -> Void
    
    @FocusState private var isFocused: Bool
    
    private var currencyInfo: CurrencyInfo {
        CurrencyInfo.currencyInfo(for: currency)
    }
    
    var body: some View {
        HStack(spacing: 8) {
            Text(currencyInfo.symbol)
                .font(.title2)
                .fontWeight(.medium)
                .foregroundColor(.secondary)
            
            TextField("0", text: $text)
                .keyboardType(.decimalPad)
                .font(.system(size: 28, weight: .semibold, design: .default))
                .multilineTextAlignment(.trailing)
                .focused($isFocused)
                .onTapGesture {
                    if !isEditing {
                        text = ""
                        isEditing = true
                    }
                }
                .onChange(of: text) { oldValue, newValue in
                    onTextChange(newValue)
                }
                .onChange(of: isFocused) { oldValue, newValue in
                    isEditing = newValue
                    if !newValue && text.isEmpty {
                        text = "0"
                    }
                }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white)
                .stroke(isFocused ? Color.blue.opacity(0.6) : Color.gray.opacity(0.15), lineWidth: 2)
        )
        .animation(.easeInOut(duration: 0.2), value: isFocused)
    }
}

#Preview {
    @Previewable @State var text = "1000.50"
    @Previewable @State var isEditing = false
    
    return AmountInputView(
        text: $text,
        currency: "USD",
        isEditing: $isEditing,
        onTextChange: { _ in }
    )
    .padding()
}