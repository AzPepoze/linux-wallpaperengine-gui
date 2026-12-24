#include "test_main.h"

#include <QGuiApplication>

// ============================
// Entry point
// ============================

int main(int argc, char *argv[]) {
    QGuiApplication app(argc, argv);
    return lwpe_gui_test::runAll(argc, argv);
}
