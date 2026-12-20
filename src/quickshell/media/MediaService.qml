pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// Single source of truth for media playback. Picks the player to show among the
// MPRIS players and exposes its track data and playback controls.
Singleton {
    id: root

    // dbusName of the player chosen with cyclePlayer(); empty = automatic.
    property string pinnedName: ""

    // playerctld mirrors other players, so it would appear twice.
    readonly property var players: Mpris.players.values.filter(p => !p.dbusName.includes("playerctld"))
    // Priority: pinned player, then the first one playing, then the first one.
    readonly property MprisPlayer player: {
        const list = root.players;
        return list.find(p => p.dbusName === root.pinnedName)
            || list.find(p => p.isPlaying)
            || list[0]
            || null;
    }

    readonly property bool available: player !== null
    readonly property bool hasMultiple: players.length > 1
    readonly property bool playing: player?.isPlaying ?? false

    readonly property string identity: player?.identity ?? ""
    readonly property string title: player?.trackTitle ?? ""
    readonly property string artist: player?.trackArtist ?? ""
    readonly property string artUrl: player?.trackArtUrl ?? ""

    // Seconds.
    readonly property real position: player?.positionSupported ? player.position : 0
    readonly property real length: player?.lengthSupported ? player.length : 0
    readonly property bool canSeek: (player?.canSeek ?? false) && (player?.positionSupported ?? false) && length > 0

    readonly property bool canPrevious: player?.canGoPrevious ?? false
    readonly property bool canToggle: player?.canTogglePlaying ?? false
    readonly property bool canNext: player?.canGoNext ?? false

    function previous(): void {
        if (canPrevious)
            player.previous();
    }

    function togglePlaying(): void {
        if (canToggle)
            player.togglePlaying();
    }

    function next(): void {
        if (canNext)
            player.next();
    }

    function seek(seconds: real): void {
        if (canSeek)
            player.position = Math.max(0, Math.min(length, seconds));
    }

    function cyclePlayer(): void {
        if (!hasMultiple)
            return;
        const index = players.indexOf(player);
        pinnedName = players[(index + 1) % players.length].dbusName;
    }

    // MPRIS does not push position updates; refresh it only while playing.
    Timer {
        running: root.playing
        interval: 1000
        repeat: true
        onTriggered: root.player.positionChanged()
    }
}
