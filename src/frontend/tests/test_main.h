#pragma once

#include <QTest>

#include <functional>
#include <vector>

// ============================
// Types
// ============================

namespace wpe_test {

using Runner = std::function<int(int, char **)>;

// ============================
// State
// ============================

inline std::vector<Runner> &runners() {
    static std::vector<Runner> list;
    return list;
}

// ============================
// Helpers
// ============================

template <typename T>
struct Registrar {
    Registrar() {
        runners().push_back([](int argc, char **argv) {
            T test;
            return QTest::qExec(&test, argc, argv);
        });
    }
};

inline int runAll(int argc, char **argv) {
    int failures = 0;
    for (const Runner &run : runners()) {
        failures += run(argc, argv);
    }
    return failures;
}

} // namespace wpe_test

#define WPE_REGISTER_TEST(Class) static const wpe_test::Registrar<Class> kRegistrar_##Class{};
