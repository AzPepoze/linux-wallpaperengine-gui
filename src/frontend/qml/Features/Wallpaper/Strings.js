.pragma library

function tr(i18n, key, params) {
    void i18n.revision;
    return i18n.t(key, params || {});
}
