import SwiftUI

struct ShopView: View {
    @EnvironmentObject private var profile: ProfileStore
    @Environment(\.dismiss) private var dismiss
    let store: PurchaseService
    @State private var purchasing: StoreProduct?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(StoreProduct.allCases) { product in
                        row(product)
                    }
                } footer: {
                    Text("Test build: purchases are simulated locally. StoreKit/RevenueCat hooks into PurchaseService.")
                }
                Section {
                    Button("Reset progress", role: .destructive) { profile.reset() }
                }
            }
            .navigationTitle("Shop")
            .toolbar { Button("Done") { dismiss() } }
        }
        .preferredColorScheme(.light)
    }

    private func owned(_ product: StoreProduct) -> Bool {
        switch product {
        case .starterPack: return profile.profile.hasStarterPack
        case .doubleGold: return profile.profile.hasPermanentDoubleGold
        default: return false
        }
    }

    private func row(_ product: StoreProduct) -> some View {
        HStack(spacing: 14) {
            Image(systemName: product.symbolName)
                .font(.title2)
                .foregroundStyle(Theme.gold)
                .frame(width: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(product.title).font(.headline)
                Text(product.detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if owned(product) {
                Text("Owned").font(.subheadline.weight(.bold)).foregroundStyle(.secondary)
            } else if purchasing == product {
                ProgressView()
            } else {
                Button(product.displayPrice) { buy(product) }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.gold)
                    .foregroundStyle(Theme.ink)
                    .disabled(purchasing != nil)
            }
        }
        .padding(.vertical, 4)
    }

    private func buy(_ product: StoreProduct) {
        purchasing = product
        Task {
            if await store.purchase(product) { profile.grant(product) }
            purchasing = nil
        }
    }
}
