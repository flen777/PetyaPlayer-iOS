import SwiftUI
import WidgetKit

struct PetyaEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct PetyaTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> PetyaEntry {
        PetyaEntry(date: Date(), snapshot: WidgetSnapshot(
            title: "Pulse Matrix 01", artist: "DotDeck Synth", isPlaying: true,
            artworkPath: nil, accentArgb: 0xFFFF3B30, presetRaw: VisualizerPreset.cornerWave.rawValue
        ))
    }

    func getSnapshot(in context: Context, completion: @escaping (PetyaEntry) -> Void) {
        completion(PetyaEntry(date: Date(), snapshot: WidgetSharedStore.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PetyaEntry>) -> Void) {
        completion(Timeline(entries: [PetyaEntry(date: Date(), snapshot: WidgetSharedStore.load())], policy: .never))
    }
}

private func widgetColor(from argb: Int) -> Color {
    let r = Double((argb >> 16) & 0xFF) / 255.0
    let g = Double((argb >> 8) & 0xFF) / 255.0
    let b = Double(argb & 0xFF) / 255.0
    return Color(.sRGB, red: r, green: g, blue: b, opacity: 1.0)
}

struct PetyaPlayerWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PetyaEntry

    var body: some View {
        let snap = entry.snapshot
        let accent = widgetColor(from: snap.accentArgb)
        let title = snap.title.isEmpty ? "PetyaPlayer" : snap.title
        let artist = snap.artist.isEmpty ? "Нажмите, чтобы открыть" : snap.artist

        ZStack {
            Color(red: 0.04, green: 0.04, blue: 0.04)
            WidgetDotMatrixView(accentColor: accent, isPlaying: snap.isPlaying, preset: snap.preset)

            if family == .systemSmall {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Circle().fill(snap.isPlaying ? accent : .gray).frame(width: 8, height: 8)
                        Text(snap.isPlaying ? "PLAYING" : "STANDBY").font(.system(size: 9, weight: .bold, design: .monospaced)).foregroundColor(accent)
                        Spacer()
                    }
                    Spacer()
                    Text(title).font(.system(size: 13, weight: .bold, design: .monospaced)).foregroundColor(.white).lineLimit(2)
                    Text(artist).font(.system(size: 10, design: .monospaced)).foregroundColor(.gray).lineLimit(1)
                    WidgetBeatBarView(accentColor: accent, isPlaying: snap.isPlaying, barCount: 16).frame(height: 10)
                    HStack {
                        Spacer()
                        Link(destination: URL(string: "petyaplayer://playpause")!) {
                            Image(systemName: snap.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 13, weight: .bold)).foregroundColor(.white)
                                .frame(width: 30, height: 30).background(accent).clipShape(Circle())
                        }
                    }
                }.padding(12)
            } else {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(snap.isPlaying ? "PETYAPLAYER // PLAYING" : "PETYAPLAYER // STANDBY")
                            .font(.system(size: 9, weight: .bold, design: .monospaced)).foregroundColor(accent)
                        Text(title).font(.system(size: 15, weight: .bold, design: .monospaced)).foregroundColor(.white).lineLimit(1)
                        Text(artist).font(.system(size: 11, design: .monospaced)).foregroundColor(.gray).lineLimit(1)
                        WidgetBeatBarView(accentColor: accent, isPlaying: snap.isPlaying, barCount: 24).frame(height: 12).padding(.top, 4)
                    }
                    Spacer()
                    HStack(spacing: 8) {
                        Link(destination: URL(string: "petyaplayer://prev")!) {
                            Image(systemName: "backward.end.fill").foregroundColor(.white).frame(width: 30, height: 30)
                        }
                        Link(destination: URL(string: "petyaplayer://playpause")!) {
                            Image(systemName: snap.isPlaying ? "pause.fill" : "play.fill").foregroundColor(.white)
                                .frame(width: 40, height: 40).background(accent).clipShape(Circle())
                        }
                        Link(destination: URL(string: "petyaplayer://next")!) {
                            Image(systemName: "forward.end.fill").foregroundColor(.white).frame(width: 30, height: 30)
                        }
                    }
                }.padding(14)
            }
        }
    }
}

@main
struct PetyaPlayerWidget: Widget {
    let kind = "PetyaPlayerWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PetyaTimelineProvider()) { entry in
            if #available(iOS 17.0, *) {
                PetyaPlayerWidgetView(entry: entry)
                    .containerBackground(Color(red: 0.04, green: 0.04, blue: 0.04), for: .widget)
            } else {
                PetyaPlayerWidgetView(entry: entry)
            }
        }
        .configurationDisplayName("PetyaPlayer")
        .description("Управление воспроизведением и волна Halftone Dot Matrix.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}