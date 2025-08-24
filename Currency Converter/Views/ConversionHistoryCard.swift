import SwiftUI
import Foundation

struct ConversionHistoryCard: View {
    let conversion: ConversionHistory
    let onTap: () -> Void
    
    private var fromCurrencyInfo: CurrencyInfo {
        CurrencyInfo.currencyInfo(for: conversion.fromCurrency)
    }
    
    private var toCurrencyInfo: CurrencyInfo {
        CurrencyInfo.currencyInfo(for: conversion.toCurrency)
    }
    
    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 12) {
                // Currency pair header
                HStack(spacing: 6) {
                    Text(fromCurrencyInfo.emoji)
                        .font(.body)
                    Text(conversion.fromCurrency)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                    
                    Image(systemName: "arrow.right")
                        .font(.caption)
                        .foregroundColor(ColorTheme.fromCurrencyAccent)
                    
                    Text(toCurrencyInfo.emoji)
                        .font(.body)
                    Text(conversion.toCurrency)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                    
                    Spacer()
                }
                .foregroundColor(.primary)
                
                // Amounts
                VStack(alignment: .leading, spacing: 4) {
                    Text(CurrencyConverter.shared.formatCurrencySmartly(conversion.fromAmount, currency: conversion.fromCurrency))
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)
                    
                    Text(CurrencyConverter.shared.formatCurrencySmartly(conversion.toAmount, currency: conversion.toCurrency))
                        .font(.body)
                        .foregroundColor(.secondary)
                }
                
                // Timestamp
                Text(conversion.timestamp, style: .relative)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(16)
            .frame(width: 160, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.white)
                    .shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: 4)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

struct StarredCurrencyPairCard: View {
    let fromCurrency: String
    let toCurrency: String
    let onTap: () -> Void
    let onRemove: () -> Void
    
    @State private var isShowingRemoveConfirmation = false
    
    private var fromCurrencyInfo: CurrencyInfo {
        CurrencyInfo.currencyInfo(for: fromCurrency)
    }
    
    private var toCurrencyInfo: CurrencyInfo {
        CurrencyInfo.currencyInfo(for: toCurrency)
    }
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 12) {
                HStack {
                    Spacer()
                    Button(action: {
                        isShowingRemoveConfirmation = true
                    }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.caption)
                            .foregroundColor(.gray.opacity(0.6))
                    }
                }
                
                HStack(spacing: 12) {
                    VStack(spacing: 4) {
                        Text(fromCurrencyInfo.emoji)
                            .font(.title)
                        Text(fromCurrency)
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                    }
                    
                    Image(systemName: "arrow.right")
                        .font(.subheadline)
                        .foregroundColor(ColorTheme.fromCurrencyAccent)
                    
                    VStack(spacing: 4) {
                        Text(toCurrencyInfo.emoji)
                            .font(.title)
                        Text(toCurrency)
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                    }
                }
                
                Spacer()
            }
            .padding(16)
            .frame(width: 120, height: 100)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.blue.opacity(0.05))
                    .stroke(Color.blue.opacity(0.2), lineWidth: 1.5)
            )
        }
        .buttonStyle(PlainButtonStyle())
        .confirmationDialog(
            "Remove starred pair?",
            isPresented: $isShowingRemoveConfirmation,
            titleVisibility: .visible
        ) {
            Button("Remove", role: .destructive) {
                onRemove()
            }
            Button("Cancel", role: .cancel) { }
        }
    }
}

#Preview {
    HStack {
        ConversionHistoryCard(
            conversion: ConversionHistory(
                fromAmount: 100.50,
                fromCurrency: "USD",
                toAmount: 85.25,
                toCurrency: "EUR",
                timestamp: Date()
            ),
            onTap: { }
        )
        
        StarredCurrencyPairCard(
            fromCurrency: "USD",
            toCurrency: "EUR",
            onTap: { },
            onRemove: { }
        )
    }
    .padding()
}