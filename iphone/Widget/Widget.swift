import SwiftUI
import WidgetKit

struct Chvila: TimelineEntry { let date: Date }
struct Zdroj: TimelineProvider {
    func placeholder(in context: Context) -> Chvila { Chvila(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (Chvila) -> Void) { completion(Chvila(date: .now)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Chvila>) -> Void) { completion(Timeline(entries: [Chvila(date: .now)], policy: .never)) }
}
struct Tlacidlo: View {
    @Environment(\.widgetFamily) private var druh
    var body: some View {
        Group {
            if druh == .accessoryCircular { ZStack { AccessoryWidgetBackground(); Image(systemName: "waveform").font(.title2) } }
            else if druh == .accessoryRectangular { Label("Mayday", systemImage: "waveform").font(.headline) }
            else { VStack(alignment: .leading) { Image(systemName: "waveform").font(.system(size: 44, weight: .semibold)).foregroundStyle(Color(red: 1, green: 0.77, blue: 0.2)); Spacer(); Text("Mayday").font(.title2.bold()); Text("Ťukni a hovor").font(.caption).foregroundStyle(.secondary) }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).environment(\.colorScheme, .dark) }
        }.containerBackground(Color(red: 0.03, green: 0.04, blue: 0.06), for: .widget).widgetURL(URL(string: "kaimayday://diktuj"))
    }
}
@main struct MaydayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "mayday", provider: Zdroj()) { _ in Tlacidlo() }.configurationDisplayName("KAI Mayday").description("Ťukni a diktuj. Widget sám nepočúva.").supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular])
    }
}
