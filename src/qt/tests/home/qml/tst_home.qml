import QtQuick
import QtTest
import Wpe.Features.Home
import Wpe.Features.Wallpaper

TestCase {
    id: suite

    name: "Home"
    width: 1200
    height: 800
    when: windowShown
    visible: true

    Item {
        id: stage

        anchors.fill: parent
    }

    function make(qml) {
        return Qt.createQmlObject("import QtQuick; import Wpe.Features.Home; import Wpe.Features.Wallpaper; " + qml, stage, "dyn")
    }

    function test_wallpaper_cards_instantiate() {
        const grid = suite.make('WallpaperCard { index: 0; folderId: "x"; title: "Alpha"; preview: ""; approved: false; isWorkshop: false }')
        verify(grid !== null)
        grid.destroy()
        const list = suite.make('WallpaperCardList { index: 0; folderId: "x"; title: "Alpha"; preview: ""; approved: false; isWorkshop: true; tags: []; type: "" }')
        verify(list !== null)
        list.destroy()
    }

    function test_small_components_instantiate() {
        for (const qml of [
            'DownloadedBadge { size: 14 }',
            'PathWarning { type: "workshop"; i18n: ctxI18n }',
            'PathWarning { type: "assets"; i18n: ctxI18n }',
            'StatItem { iconName: "visibility"; label: "1" }'
        ]) {
            const item = suite.make(qml)
            verify(item !== null, qml)
            item.destroy()
        }
    }

    function test_toolbar_and_search_instantiate() {
        const toolbar = suite.make('WallpaperToolbar { i18n: ctxI18n }')
        verify(toolbar !== null)
        toolbar.destroy()
        const search = suite.make('StatusSearch { i18n: ctxI18n; activeTitle: "Alpha" }')
        verify(search !== null)
        search.destroy()
    }

    function test_home_view_shows_canned_grid() {
        const view = suite.make('HomeView { i18n: ctxI18n; settings: ctxSettings; wallpapers: ctxWallpapers; library: ctxLibrary; screens: ctxScreens; playlists: ctxPlaylists; themes: ctxThemes; markup: ctxMarkup; properties: ctxProps }')
        verify(view !== null)
        compare(ctxLibrary.count, 4)
        compare(ctxWallpapers.loading, false)
        compare(ctxWallpapers.workshopPathValid, true)
        compare(ctxWallpapers.wallpaperEnginePathValid, true)
        compare(ctxPlaylists.count, 0)
        const grid = findChild(view, "wallpaperGrid")
        verify(grid !== null)
        compare(grid.active, true)
        view.destroy()
    }
}
