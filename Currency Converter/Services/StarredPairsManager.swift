import Foundation
import CoreData
import Combine

struct StarredCurrencyPair {
    let id = UUID()
    let fromCurrency: String
    let toCurrency: String
    let createdAt: Date
}

class StarredPairsManager: ObservableObject {
    static let shared = StarredPairsManager()
    
    @Published var starredPairs: [StarredCurrencyPair] = []
    
    private let persistenceController = PersistenceController.shared
    private var cancellables = Set<AnyCancellable>()
    
    init() {
        loadStarredPairs()
    }
    
    func addStarredPair(from: String, to: String) {
        // Check if pair already exists
        if starredPairs.contains(where: { $0.fromCurrency == from && $0.toCurrency == to }) {
            return
        }
        
        let context = persistenceController.container.viewContext
        let entity = StarredPairEntity(context: context)
        
        entity.id = UUID()
        entity.fromCurrency = from
        entity.toCurrency = to
        entity.createdAt = Date()
        entity.order = Int16(starredPairs.count) // Add at the end
        
        do {
            try context.save()
            loadStarredPairs()
        } catch {
            print("Failed to save starred pair: \(error)")
        }
    }
    
    func removeStarredPair(from: String, to: String) {
        let context = persistenceController.container.viewContext
        let request: NSFetchRequest<StarredPairEntity> = StarredPairEntity.fetchRequest()
        request.predicate = NSPredicate(format: "fromCurrency == %@ AND toCurrency == %@", from, to)
        
        do {
            let entities = try context.fetch(request)
            for entity in entities {
                context.delete(entity)
            }
            try context.save()
            loadStarredPairs()
        } catch {
            print("Failed to remove starred pair: \(error)")
        }
    }
    
    func isStarred(from: String, to: String) -> Bool {
        return starredPairs.contains { $0.fromCurrency == from && $0.toCurrency == to }
    }
    
    func movePair(from source: IndexSet, to destination: Int) {
        // Update the in-memory array
        starredPairs.move(fromOffsets: source, toOffset: destination)
        
        // Update the order in Core Data
        updateOrderInCoreData()
    }
    
    private func updateOrderInCoreData() {
        let context = persistenceController.container.viewContext
        
        // Update each pair with its new order index
        for (index, pair) in starredPairs.enumerated() {
            let request: NSFetchRequest<StarredPairEntity> = StarredPairEntity.fetchRequest()
            request.predicate = NSPredicate(format: "fromCurrency == %@ AND toCurrency == %@", 
                                          pair.fromCurrency, pair.toCurrency)
            
            do {
                let entities = try context.fetch(request)
                if let entity = entities.first {
                    entity.order = Int16(index)
                }
            } catch {
                print("Failed to update order for pair: \(error)")
            }
        }
        
        // Save the context
        do {
            try context.save()
        } catch {
            print("Failed to save reordered pairs: \(error)")
        }
    }
    
    private func loadStarredPairs() {
        let context = persistenceController.container.viewContext
        let request: NSFetchRequest<StarredPairEntity> = StarredPairEntity.fetchRequest()
        request.sortDescriptors = [
            NSSortDescriptor(keyPath: \StarredPairEntity.order, ascending: true),
            NSSortDescriptor(keyPath: \StarredPairEntity.createdAt, ascending: false) // Fallback for pairs without order
        ]
        
        do {
            let entities = try context.fetch(request)
            starredPairs = entities.compactMap { entity in
                guard let fromCurrency = entity.fromCurrency,
                      let toCurrency = entity.toCurrency,
                      let createdAt = entity.createdAt else {
                    return nil
                }
                
                return StarredCurrencyPair(
                    fromCurrency: fromCurrency,
                    toCurrency: toCurrency,
                    createdAt: createdAt
                )
            }
        } catch {
            print("Failed to load starred pairs: \(error)")
        }
    }
}