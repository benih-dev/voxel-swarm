import SwiftUI

struct ShopView: View {
    @EnvironmentObject private var profile: ProfileStore
    @Environment(\.dismiss) private var dismiss
    let store: PurchaseService
    @State private var prices: [StoreProduct: String] = [:]
    @State private var isLoading = true
    @State private var busy = false
    @State private var purchasing: StoreProduct?
    @State private var alert: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(StoreProduct.allCases) { product in
                        row(product)
                    }
                } footer: {
                    if !isLoading && prices.isEmpty {
                        Text("The App Store is unavailable right now. Check your connection and try again later.")
                    } else {
                        Text("Gold is also earned by playing. Purchases are processed by the App Store.")
                    }
                }
                Section {
                    Button("Restore Purchases", action: restore)
                        .disabled(busy)
                }
                #if DEBUG
                Section {
                    Button("Reset progress", role: .destructive) { profile.reset() }
                }
                #endif
            }
            .navigationTitle("Shop")
            .toolbar { Button("Done") { dismiss() } }
            .task {
                await store.loadProducts()
                prices = store.displayPrices
                isLoading = false
            }
            .alert(alert ?? "", isPresented: Binding(get: { alert != nil }, set: { if !$0 { alert = nil } })) {
                Button("OK", role: .cancel) {}
            }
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
            } else if purchasing == product || (isLoading && prices.isEmpty) {
                ProgressView()
            } else if let price = prices[product] {
                Button(price) { buy(product) }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.gold)
                    .foregroundStyle(Theme.ink)
                    .disabled(busy)
            } else {
                Text("Unavailable").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private func buy(_ product: StoreProduct) {
        purchasing = product
        busy = true
        Task {
            switch await store.purchase(product) {
            case .purchased: profile.grant(product)
            case .pending: alert = "Your purchase is waiting for approval. It will be added once approved."
            case .failed: alert = "The purchase could not be completed. You have not been charged."
            case .cancelled: break
            }
            purchasing = nil
            busy = false
        }
    }

    private func restore() {
        busy = true
        Task {
            let owned = await store.ownedNonConsumables(syncWithAppStore: true)
            owned.forEach(profile.grant)
            alert = owned.isEmpty ? "No previous purchases to restore." : "Purchases restored."
            busy = false
        }
    }
}
