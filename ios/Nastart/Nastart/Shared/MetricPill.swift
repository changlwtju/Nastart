import SwiftUI

struct MetricPill: View {
    let titleKey: LocalizedStringKey
    let value: String
    let progress: Double?
    let symbolName: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 5) {
                if let symbolName {
                    Image(systemName: symbolName)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AppTheme.accent)
                }

                Text(titleKey)
                    .nastartTextRole(.metadata)
                    .foregroundStyle(AppTheme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(value)
                .nastartTextRole(.rowTitle, weight: .semibold)
                .monospacedDigit()
                .fixedSize(horizontal: false, vertical: true)

            if let progress {
                MetricProgressBar(value: progress)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppTheme.cardVerticalInset)
        .nastartSurface()
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardRowCornerRadius, style: .continuous))
    }
}

struct MetricProgressBar: View {
    let value: Double

    private var clamped: Double { min(max(value, 0), 1) }

    var body: some View {
        GeometryReader { proxy in
            let fillWidth = max(clamped > 0 ? 6 : 0, proxy.size.width * clamped)
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(AppTheme.pillFill)
                Capsule()
                    .fill(AppTheme.accent)
                    .frame(width: min(proxy.size.width, fillWidth))
            }
        }
        .frame(height: 6)
        .frame(maxWidth: .infinity)
    }
}

struct MetricPillSpec: Identifiable {
    let id: String
    let titleKey: LocalizedStringKey
    let value: String
    let progress: Double?
    let symbolName: String?

    init(_ titleKey: String, value: String, progress: Double? = nil, symbolName: String? = nil) {
        self.id = titleKey
        self.titleKey = LocalizedStringKey(titleKey)
        self.value = value
        self.progress = progress
        self.symbolName = symbolName ?? Self.defaultSymbolName(for: titleKey)
    }

    private static func defaultSymbolName(for titleKey: String) -> String? {
        switch titleKey {
        case "metric.cpu": return "cpu"
        case "metric.memory", "metric.memory_ram": return "memorychip"
        case "metric.storage": return "internaldrive"
        case "metric.tls": return "lock.shield"
        case "metric.uptime": return "clock"
        default: return nil
        }
    }
}

struct MetricPillRow: View {
    let metrics: [MetricPillSpec]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                ForEach(metrics) { metric in
                    MetricPill(titleKey: metric.titleKey, value: metric.value, progress: metric.progress, symbolName: metric.symbolName)
                }
            }

            VStack(spacing: 10) {
                ForEach(metrics) { metric in
                    MetricPill(titleKey: metric.titleKey, value: metric.value, progress: metric.progress, symbolName: metric.symbolName)
                }
            }
        }
    }
}
