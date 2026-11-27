cmake_minimum_required(VERSION 3.24)
project(Skyzzy VERSION 1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 6.8 REQUIRED COMPONENTS Quick QuickControls2 Test)
qt_standard_project_setup(REQUIRES 6.8)

# Logica pura (senza UI): condivisa da app e test.
qt_add_library(skyzzy_engine STATIC
    src/paintengine.h src/paintengine.cpp
)
target_include_directories(skyzzy_engine PUBLIC src)
target_link_libraries(skyzzy_engine PUBLIC Qt6::Gui)

set_source_files_properties(qml/Theme.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)

qt_add_executable(skyzzy src/main.cpp)
qt_add_qml_module(skyzzy
    URI Skyzzy
    VERSION 1.0
    RESOURCE_PREFIX /qt/qml
    SOURCES
        src/canvasitem.h src/canvasitem.cpp
    QML_FILES
        qml/Main.qml
        qml/Theme.qml
        qml/Icon.qml
        qml/ShelfButton.qml
        qml/Chip.qml
        qml/Panel.qml
        qml/AppMenu.qml
        qml/AppMenuItem.qml
        qml/AppDialog.qml
        qml/ColorPickerDialog.qml
        qml/NumberField.qml
)
qt_add_resources(skyzzy logo PREFIX / FILES assets/logo.png)
if(WIN32)
    enable_language(RC)
    target_sources(skyzzy PRIVATE assets/app.rc)
endif()
target_include_directories(skyzzy PRIVATE src)
target_link_libraries(skyzzy PRIVATE skyzzy_engine Qt6::Quick Qt6::QuickControls2)
set_target_properties(skyzzy PROPERTIES WIN32_EXECUTABLE TRUE)
if(WIN32)
    target_link_libraries(skyzzy PRIVATE dwmapi)
endif()

enable_testing()
qt_add_executable(test_engine tests/test_engine.cpp)
target_link_libraries(test_engine PRIVATE skyzzy_engine Qt6::Test)
add_test(NAME engine COMMAND test_engine)

qt_add_executable(test_canvas tests/test_canvas.cpp src/canvasitem.h src/canvasitem.cpp)
target_link_libraries(test_canvas PRIVATE skyzzy_engine Qt6::Quick Qt6::Test)
add_test(NAME canvas COMMAND test_canvas)

# I test trovano le DLL di Qt anche senza averle nel PATH.
set_tests_properties(engine canvas PROPERTIES
    ENVIRONMENT_MODIFICATION "PATH=path_list_prepend:$<TARGET_FILE_DIR:Qt6::Core>")
