//
//  ContentView.swift
//  tally
//
//  Created by Ngonidzashe  Mangudya on 2026/04/21.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        UsageMenuBarView(store: UsageStore.preview)
            .frame(width: 480, height: 560)
    }
}

#Preview {
    ContentView()
}
