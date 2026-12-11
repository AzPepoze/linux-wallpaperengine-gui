import QtQuick
import QtTest
import LwpeGui.Features.Playlist

TestCase {
    id: suite

    name: "Playlist"
    width: 1200
    height: 800
    when: windowShown
    visible: true

    Item {
        id: stage

        anchors.fill: parent
    }

    function make(qml) {
        return Qt.createQmlObject("import QtQuick; import LwpeGui.Features.Playlist; " + qml, stage, "dyn")
    }

    function test_item_path_parses_wallpaper_id() {
        compare(ctxPlaylists.wallpaperIdFromItem("Z:/steam/steamapps/workshop/content/431960/3000000001/scene.pkg"), "3000000001")
        compare(ctxPlaylists.wallpaperIdFromItem("Z:/opt/defaultprojects/local-alpha/scene.pkg"), "local-alpha")
        compare(ctxPlaylists.wallpaperIdFromItem("Z:/tmp/other.pkg"), "")
    }

    function test_create_rename_delete_send_playlist_methods() {
        const manager = suite.make('PlaylistManager { i18n: ctxI18n; playlists: ctxPlaylists; settings: ctxSettings; screens: ctxScreens; wallpapers: ctxWallpapers }')
        verify(manager !== null)

        manager.createPlaylist("Calm")
        const created = ctxProbe.expect("create-playlist")
        compare(created.method, "create-playlist")
        compare(created.params.name, "Calm")
        ctxProbe.reply(created, {success: true})
        const listedAfterCreate = ctxProbe.expect("get-playlists")
        verify(listedAfterCreate.method === "get-playlists")
        ctxProbe.reply(listedAfterCreate, {success: true, playlists: [{name: "Calm", items: [], settings: {delay: 60}}]})
        tryCompare(manager, "playlistName", "Calm")

        manager.renamePlaylist("Calm Two")
        const renamed = ctxProbe.expect("rename-playlist")
        compare(renamed.method, "rename-playlist")
        compare(renamed.params.oldName, "Calm")
        compare(renamed.params.newName, "Calm Two")
        ctxProbe.reply(renamed, {success: true})
        const listedAfterRename = ctxProbe.expect("get-playlists")
        verify(listedAfterRename.method === "get-playlists")
        ctxProbe.reply(listedAfterRename, {success: true, playlists: [{name: "Calm Two", items: [], settings: {delay: 60}}]})
        tryCompare(manager, "playlistName", "Calm Two")

        manager.deletePlaylist()
        const removed = ctxProbe.expect("delete-playlist")
        compare(removed.method, "delete-playlist")
        compare(removed.params.name, "Calm Two")
        ctxProbe.reply(removed, {success: true})
        const listedAfterDelete = ctxProbe.expect("get-playlists")
        verify(listedAfterDelete.method === "get-playlists")
        ctxProbe.reply(listedAfterDelete, {success: true, playlists: []})
        tryCompare(manager, "playlistName", "")
        manager.destroy()
    }
}
