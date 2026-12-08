pragma Singleton

// qmllint disable unqualified

import QtQuick
import Wpe.App

QtObject {
    function t(key, params) {
        void I18n.revision
        return I18n.t(key, params ?? {})
    }
}
