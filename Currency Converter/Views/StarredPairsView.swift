import SwiftUI

struct StarredPairsView: View {
    @StateObject private var starredPairsManager = StarredPairsManager.shared
    let onSelectPair: (String, String) -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if !starredPairsManager.starredPairs.isEmpty {
                Text("Starred Pairs")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(.primary)
                
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 16) {
                        ForEach(starredPairsManager.starredPairs, id: \.id) { pair in
                            StarredCurrencyPairCard(
                                fromCurrency: pair.fromCurrency,
                                toCurrency: pair.toCurrency,
                                onTap: {
                                    onSelectPair(pair.fromCurrency, pair.toCurrency)
                                },
                                onRemove: {
                                    starredPairsManager.removeStarredPair(
                                        from: pair.fromCurrency,
                                        to: pair.toCurrency
                                    )
                                }
                            )
                        }
                    }
                    .padding(.horizontal, 4)
                }
            }
        }
    }
}

#Preview {
    StarredPairsView { from, to in
        print("Selected pair: \(from) -> \(to)")
    }
    .padding()
}