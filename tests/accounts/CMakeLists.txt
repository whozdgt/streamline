# Signing in and out, and two people sharing one device: nobody's things may end up with someone else. Runs the app's own
# account, to-dos, notes, playlists, points and play history against a pretend server on this machine (no internet).
#   cmake -S tests/accounts -B build-accounts && cmake --build build-accounts
#   QT_QPA_PLATFORM=offscreen ./build-accounts/accounts_test
cmake_minimum_required(VERSION 3.21)
project(accounts_test LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_AUTOMOC ON)
find_package(Qt6 6.6 REQUIRED COMPONENTS Core Gui Network Qml Quick Concurrent)
find_package(PkgConfig REQUIRED)
pkg_check_modules(MPV REQUIRED IMPORTED_TARGET mpv)
pkg_check_modules(TAGLIB REQUIRED IMPORTED_TARGET taglib)
set(SRC ${CMAKE_CURRENT_LIST_DIR}/../../src)
add_executable(accounts_test accounts_test.cpp fakeserver.h
  ${SRC}/account.cpp ${SRC}/account.h ${SRC}/safekeep.cpp ${SRC}/todos.cpp ${SRC}/todos.h ${SRC}/notes.cpp ${SRC}/notes.h
  ${SRC}/playlists.cpp ${SRC}/playlists.h ${SRC}/points.cpp ${SRC}/points.h ${SRC}/playstats.cpp ${SRC}/playstats.h
  ${SRC}/flashcards.cpp ${SRC}/flashcards.h ${SRC}/library.cpp ${SRC}/library.h ${SRC}/player.cpp ${SRC}/player.h
  ${SRC}/cover.cpp ${SRC}/cover.h ${SRC}/lyrics.cpp ${SRC}/pictures.cpp ${SRC}/pictures.h)
target_include_directories(accounts_test PRIVATE ${SRC})
target_compile_definitions(accounts_test PRIVATE STREAMLINE_TEST_BACKEND="http://127.0.0.1:38917" HAVE_MPV)
target_link_libraries(accounts_test PRIVATE Qt6::Core Qt6::Gui Qt6::Network Qt6::Qml Qt6::Quick Qt6::Concurrent PkgConfig::MPV PkgConfig::TAGLIB)
