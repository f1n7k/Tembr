import SwiftUI

/// Кнопка «скачать всё» для плейлиста и «Мне нравится».
struct DownloadAllButton: View {
    @EnvironmentObject var themes: ThemeManager
    @EnvironmentObject var downloads: DownloadManager
    let tracks: [Track]

    var body: some View {
        let t = themes.current
        let remote = tracks.filter { $0.source.canDownload }
        let busy = remote.contains(where: { downloads.isDownloading($0) })
        let done = !remote.isEmpty && remote.allSatisfy { downloads.isDownloaded($0) }
        Button { downloads.download(remote) } label: {
            ZStack {
                if busy {
                    ProgressView()
                } else {
                    Image(systemName: done ? "checkmark.circle.fill" : "arrow.down.circle")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(done ? t.accent : t.textPrimary)
                }
            }
            .frame(width: 46, height: 46)
            .background(t.surfaceHigh, in: Circle())
        }
        .buttonStyle(.plain)
        .disabled(remote.isEmpty || busy || done)
    }
}

struct DownloadsView: View {
    @EnvironmentObject var themes: ThemeManager
    @EnvironmentObject var downloads: DownloadManager
    @State var confirm = false

    var body: some View {
        let t = themes.current
        List {
            HStack {
                Text("Занято: \(downloads.sizeText)")
                    .foregroundStyle(t.textSecondary)
                Spacer()
                if !downloads.tracks.isEmpty {
                    Button("Удалить всё", role: .destructive) { confirm = true }
                        .buttonStyle(.borderless)
                }
            }
            .listRowBackground(Color.clear)
            if let e = downloads.lastError {
                Text(e)
                    .font(.system(size: 13))
                    .foregroundStyle(Color.orange)
                    .listRowBackground(Color.clear)
            }
            if !downloads.active.isEmpty {
                Text("Скачивается: \(downloads.active.count)")
                    .foregroundStyle(t.textSecondary)
                    .listRowBackground(Color.clear)
            }
            ForEach(downloads.tracks) { track in
                TrackRow(track: track, queue: downloads.tracks)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            .onDelete { offsets in
                let items = offsets.map { downloads.tracks[$0] }
                downloads.delete(items)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .contentMargins(.bottom, 22, for: .scrollContent)
        .background(t.background)
        .navigationTitle("Скачанное")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Удалить все скачанные треки?", isPresented: $confirm, titleVisibility: .visible) {
            Button("Удалить", role: .destructive) { downloads.deleteAll() }
        }
    }
}
