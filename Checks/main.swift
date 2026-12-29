import Foundation

func track(_ artist: String, _ name: String) -> Track { Track(uri: name, name: name, artists: [.init(name: artist)]) }
func match(_ raw: String, _ tracks: Track...) -> String? { bestMatch(for: Song(raw)!, in: tracks)?.name }

precondition(Song(" SAVAGES - ADORE")!.displayTitle == "Adore")
precondition(Song("GÜLŞAH  GÜRAY")!.title == nil)
precondition(Song("  ") == nil)
precondition(Song("BARIŞ MANÇO - DÖNENCE")!.displayArtist == "Barış Manço")

precondition(match("TOOTS AND THE MAYTALS - BAM BAM", track("Toots & The Maytals", "Bam Bam")) == "Bam Bam")
precondition(match("BARIŞ MANÇO - DÖNENCE", track("Barış Manço", "Dönence")) == "Dönence")
precondition(match("DEPECHE MODE - FLY ON THE WINDSCREEN",
                   track("Depeche Mode", "Fly on the Windscreen - 2006 Remaster")) != nil)
precondition(match("SAVAGES - ADORE", track("Cover Band", "Adore"), track("Savages", "Adore")) == "Adore")
precondition(match("SAVAGES - ADORE", track("Cover Band", "Adore")) == nil)
precondition(match("SAVAGES - ADORE", track("Savages", "Adore Life")) == nil)
precondition(match("SAVAGES - ADORE", track("Savages", "Adore (Radio Edit)")) != nil)
precondition(match("SAVAGES - ADORE", track("Savages", "Adore - Live at Wembley / Remastered")) == nil)
precondition(match("SAVAGES - ADORE", track("Savages", "Adore (Remix) [feat. X]")) == nil)
let start = Date()
let first = Song("SAVAGES - ADORE")!, second = Song("ROXETTE - THE LOOK")!
var timeline = Timeline()
timeline.add(first, at: start)
timeline.add(second, at: start + 100)
timeline.add(second, at: start + 105)
precondition(timeline.audible(at: start + 1) == first)
precondition(timeline.audible(at: start + 100 + Timeline.streamDelay - 1) == first)
precondition(timeline.upcoming(at: start + 101) == [second])
precondition(timeline.audible(at: start + 100 + Timeline.streamDelay) == second)
precondition(timeline.upcoming(at: start + 100 + Timeline.streamDelay).isEmpty)
precondition(timeline.latest == second)
print("Kontroller geçti")
