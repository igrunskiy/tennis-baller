cmake_minimum_required(VERSION 3.16)
project(libtennisbot VERSION 6.0.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

add_library(tennisbot SHARED src/tennisbot_c_api.cpp)
target_include_directories(tennisbot PUBLIC include)
target_compile_options(tennisbot PRIVATE -O3 -Wall -Wextra -Wno-unused-parameter)

enable_testing()
add_executable(test_core tests/test_core.cpp)
target_include_directories(test_core PRIVATE include)
target_link_libraries(test_core PRIVATE tennisbot)
target_compile_options(test_core PRIVATE -O2 -Wall -Wextra)
add_test(NAME test_core COMMAND test_core)
