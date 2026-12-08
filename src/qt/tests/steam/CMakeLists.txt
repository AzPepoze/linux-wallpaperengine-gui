find_package(Qt6 6.5 REQUIRED COMPONENTS Test)

function(wpe_steam_add_test name)
    add_executable(${name} ${name}.cpp)
    set_target_properties(${name} PROPERTIES AUTOMOC ON CXX_STANDARD 20 CXX_STANDARD_REQUIRED ON)
    target_link_libraries(${name} PRIVATE wpe_steam Qt6::Test)
    add_test(NAME ${name} COMMAND ${name})
endfunction()

wpe_steam_add_test(tst_steam_query)
wpe_steam_add_test(tst_steam_service)
wpe_steam_add_test(tst_steam_live)
wpe_steam_add_test(tst_steam_lookup)
