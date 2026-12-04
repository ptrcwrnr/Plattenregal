import Foundation

/// A full Discogs release (`/releases/<id>`). Only what the collection sync's
/// basic information lacks is read from it – tracklist, country and videos;
/// everything else comes with the sync (`DiscogsBasicInformation`).
nonisolated struct DiscogsReleaseDTO: Decodable, Sendable {
    /// One entry of Discogs' tracklist. `type_` tells a track from a heading
    /// between tracks ("Logo Side", "Disc 1", "The Remixes") and from an
    /// index track, which lists its parts in `sub_tracks`. Missing in older
    /// answers: then it is a track.
    struct TrackDTO: Decodable, Sendable {
        let position: String?
        let title: String
        let duration: String?
        let type_: String?
        let sub_tracks: [TrackDTO]?
    }
    struct VideoDTO: Decodable, Sendable { let uri: String?; let title: String? }
    let id: Int
    let country: String?
    let tracklist: [TrackDTO]?
    let videos: [VideoDTO]?
    /// The videos on YouTube, in Discogs' order, always over https. Users
    /// enter them on Discogs; the popover promises YouTube, so any other
    /// address is dropped (the track then searches). Stored apart from the
    /// release (`ReleaseVideoList.store`).
    var releaseVideos: [ReleaseVideo] {
        (videos ?? []).compactMap { video in
            guard let uri = video.uri, var url = URLComponents(string: uri),
                  url.scheme == "https" || url.scheme == "http",
                  let host = url.host?.lowercased(), Self.youTubeHosts.contains(host) else { return nil }
            url.scheme = "https"
            guard let address = url.string else { return nil }
            return ReleaseVideo(title: video.title ?? "", url: address)
        }
    }
    private static let youTubeHosts: Set<String> = ["youtube.com", "www.youtube.com", "m.youtube.com", "music.youtube.com", "youtu.be"]
    /// Leaves everything else (and `basicInformation`) untouched, so the next
    /// collection sync doesn't see the release as changed.
    func applyDetails(to release: Release) {
        release.tracks = Self.tracks(tracklist ?? [])
        release.country = country ?? ""
        release.detailsFetchedAt = .now
    }

    /// The playable tracks, as Discogs lists them: headings are left out –
    /// they named no track but showed up as one in the popover (a YouTube
    /// search for "Artist Logo Side"), in searches and in the export. An
    /// index track stays, followed by its parts, as on Discogs' own page.
    static func tracks(_ entries: [TrackDTO]) -> [Track] {
        entries.flatMap { entry -> [Track] in
            if entry.type_ == "heading" { return [] }
            let track = Track(position: entry.position ?? "", title: entry.title, duration: entry.duration ?? "")
            return [track] + tracks(entry.sub_tracks ?? [])
        }
    }

    /// Tracklists loaded before headings were left out
    /// (`tracklistHeadingsDropped`) are loaded once more when they look like
    /// they hold one: an entry without position and length beside entries
    /// with a position. Loaded again, they are dated after that day and
    /// never asked twice – even if a real track has neither.
    nonisolated static let tracklistHeadingsDropped = Date(timeIntervalSince1970: 1_796_342_400) // 04.12.2026, 00:00 UTC

    static func mayHoldHeadings(_ tracks: [Track]) -> Bool {
        tracks.contains { $0.position.isEmpty && $0.duration.isEmpty }
            && tracks.contains { !$0.position.isEmpty }
    }
}
