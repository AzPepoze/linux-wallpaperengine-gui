#include <cstdlib>

// Runs before main() so QGuiApplication opens the offscreen platform instead of a desktop window.
namespace {
[[maybe_unused]] const int kHeadlessEnv = setenv("QT_QPA_PLATFORM", "offscreen", 1);
}
