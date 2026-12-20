import SwiftUI

/// Disabled detail rows at the top of the menu, one per metric in label order.
/// Adding a metric means adding one `DetailRow`.
struct MetricRows: View {
    let store: MetricsStore

    var body: some View {
        DetailRow(Format.cpuDetail(store.cpu))
        DetailRow(Format.memoryDetail(store.memory))
        DetailRow(Format.diskDetail(store.disk))
        DetailRow(Format.networkDetail(store.network))
    }
}

private struct DetailRow: View {
    let title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Button(title) {}
            .disabled(true)
    }
}
