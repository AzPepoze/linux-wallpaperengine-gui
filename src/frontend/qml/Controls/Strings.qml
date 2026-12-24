pragma Singleton

// qmllint disable unqualified

import QtQuick

QtObject {
    property var i18n: null

    function t(key, params) {
        if (i18n === null)
            return key
        void i18n.revision
        return i18n.t(key, params ?? {})
    }
}
