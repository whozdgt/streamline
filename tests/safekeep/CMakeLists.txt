# How the sign-in key is kept (src/safekeep.cpp). Means most on Windows, where it's sealed:
#   cmake -S tests/safekeep -B build-safekeep && cmake --build build-safekeep && ./build-safekeep/safekeep_test
cmake_minimum_required(VERSION 3.21)
project(safekeep_test LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 20)
find_package(Qt6 REQUIRED COMPONENTS Core)
set(SRC ${CMAKE_CURRENT_LIST_DIR}/../../src)
add_executable(safekeep_test safekeep_test.cpp ${SRC}/safekeep.cpp)
target_include_directories(safekeep_test PRIVATE ${SRC})
target_link_libraries(safekeep_test PRIVATE Qt6::Core)
if(WIN32)
  target_link_libraries(safekeep_test PRIVATE crypt32)
endif()
