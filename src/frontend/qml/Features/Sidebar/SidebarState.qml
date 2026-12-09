pragma Singleton

import QtQuick

QtObject {
    // Shared by every sidebar instance, so changing pages does not count as a new pick
    property string lastPickedFolder: ""
}
