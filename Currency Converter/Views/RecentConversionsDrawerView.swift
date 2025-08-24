import SwiftUI
import Foundation

struct RecentConversionsDrawerView: View {
    @ObservedObject var viewModel: CurrencyConverterViewModel
    @Binding var isPresented: Bool
    
    var body: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 0) {
                // Header
                VStack(alignment: .leading, spacing: 8) {
                    Text("Recent Conversions")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)
                    
                    Text("\(viewModel.conversionHistory.count) conversions")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 16)
                
                Divider()
                
                // Conversions list
                if viewModel.conversionHistory.isEmpty {
                    VStack(spacing: 16) {
                        Spacer()
                        
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 48))
                            .foregroundColor(.gray.opacity(0.5))
                        
                        Text("No recent conversions")
                            .font(.headline)
                            .foregroundColor(.secondary)
                        
                        Text("Your conversion history will appear here")
                            .font(.body)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 40)
                        
                        Spacer()
                    }
                } else {
                    List {
                        ForEach(viewModel.conversionHistory, id: \.id) { conversion in
                            RecentConversionRowView(
                                conversion: conversion,
                                onTap: {
                                    viewModel.selectConversion(conversion)
                                    isPresented = false
                                }
                            )
                        }
                        .onDelete(perform: deleteConversions)
                    }
                    .listStyle(PlainListStyle())
                }
                
                Spacer()
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .navigationBarLeading) {
                    if !viewModel.conversionHistory.isEmpty {
                        Button("Clear All") {
                            withAnimation(.easeInOut(duration: 0.3)) {
                                viewModel.clearConversionHistory()
                            }
                        }
                        .font(.body)
                        .foregroundColor(.red)
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        isPresented = false
                    }
                    .font(.body)
                    .fontWeight(.semibold)
                }
            }
        }
    }
    
    private func deleteConversions(at offsets: IndexSet) {
        withAnimation(.easeInOut(duration: 0.3)) {
            viewModel.deleteConversions(at: offsets)
        }
    }
}

struct RecentConversionRowView: View {
    let conversion: ConversionHistory
    let onTap: () -> Void
    
    private func getCurrencyEmoji(for currency: String) -> String {
        return CurrencyInfo.currencyInfo(for: currency).emoji
    }
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 12) {
                // Currency pair and timestamp
                HStack {
                    HStack(spacing: 8) {
                        Text(getCurrencyEmoji(for: conversion.fromCurrency))
                            .font(.body)
                        Text(conversion.fromCurrency)
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                        
                        Image(systemName: "arrow.right")
                            .font(.caption)
                            .foregroundColor(ColorTheme.fromCurrencyAccent)
                        
                        Text(getCurrencyEmoji(for: conversion.toCurrency))
                            .font(.body)
                        Text(conversion.toCurrency)
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                    }
                    
                    Spacer()
                    
                    Text("\(conversion.timestamp, style: .date) \(conversion.timestamp, style: .time)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                // Amounts
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("From")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(CurrencyConverter.shared.formatNumberForDisplay(conversion.fromAmount))
                            .font(.title3)
                            .fontWeight(.bold)
                            .foregroundColor(.primary)
                    }
                    
                    Spacer()
                    
                    VStack(alignment: .trailing, spacing: 4) {
                        Text("To")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(CurrencyConverter.shared.formatNumberForDisplay(conversion.toAmount))
                            .font(.title3)
                            .fontWeight(.bold)
                            .foregroundColor(.primary)
                    }
                }
            }
            .padding(.vertical, 16)
            .padding(.horizontal, 4)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

#Preview {
    @Previewable @State var isPresented = true
    
    let sampleConversions = [
        ConversionHistory(
            fromAmount: 29.35,
            fromCurrency: "USD",
            toAmount: 25.00,
            toCurrency: "EUR",
            timestamp: Date().addingTimeInterval(-300)
        ),
        ConversionHistory(
            fromAmount: 100.00,
            fromCurrency: "USD",
            toAmount: 4058.69,
            toCurrency: "COP",
            timestamp: Date().addingTimeInterval(-3600)
        )
    ]
    
    let viewModel = CurrencyConverterViewModel()
    viewModel.conversionHistory = sampleConversions
    
    return RecentConversionsDrawerView(
        viewModel: viewModel,
        isPresented: $isPresented
    )
}