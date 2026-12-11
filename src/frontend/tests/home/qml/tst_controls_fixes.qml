import QtQuick
import QtTest
import LwpeGui.Controls
import LwpeGui.Theme

TestCase {
    id: suite

    name: "ControlsFixes"
    width: 400
    height: 200
    when: windowShown
    visible: true

    Item {
        id: stage

        anchors.fill: parent
    }

    function test_rangeFillIsNotBlack() {
        const fill = Theme.rangeFill
        verify(fill.r + fill.g + fill.b > 0.5, "rangeFill must not collapse to black")
    }

    function test_capsuleActiveItemFollowsSelection() {
        const capsule = Qt.createQmlObject(
            'import QtQuick; import LwpeGui.Controls; SlidingCapsule {'
            + ' x: 0; y: 0; options: [{ id: "grid", label: "Grid" }, { id: "list", label: "List" }]; selectedId: "grid" }',
            stage, "capsule")
        tryVerify(() => capsule.activeItem !== null && capsule.activeItem.width > 0, 1000, "active pill must exist")
        compare(capsule.activeItem.modelData.id, "grid")

        capsule.selectedId = "list"
        tryVerify(() => capsule.activeItem !== null && capsule.activeItem.modelData.id === "list", 1000, "active pill must move to list")
        capsule.destroy()
    }
}
