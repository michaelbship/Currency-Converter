//
//  Currency_ConverterApp.swift
//  Currency Converter
//
//  Created by Michael B on 2025/7/26.
//

import SwiftUI

@main
struct Currency_ConverterApp: App {
    let persistenceController = PersistenceController.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
        }
    }
}
