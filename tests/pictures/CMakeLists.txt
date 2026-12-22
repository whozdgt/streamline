# Which pictures from elsewhere the app opens (src/pictures.cpp). Needs Qt, with its SVG plugin installed to mean much:
#   cmake -S tests/pictures -B build-pictures && cmake --build build-pictures
#   QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software ./build-pictures/pictures_test
cmake_minimum_required(VERSION 3.21)
project(pictures_test LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_AUTOMOC ON)
find_package(Qt6 REQUIRED COMPONENTS Core Gui Network Qml Quick)
set(SRC ${CMAKE_CURRENT_LIST_DIR}/../../src)
add_executable(pictures_test pictures_test.cpp ${SRC}/pictures.cpp ${SRC}/pictures.h)
target_include_directories(pictures_test PRIVATE ${SRC})
target_link_libraries(pictures_test PRIVATE Qt6::Core Qt6::Gui Qt6::Network Qt6::Qml Qt6::Quick)
