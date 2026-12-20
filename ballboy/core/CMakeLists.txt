cmake_minimum_required(VERSION 3.16)
project(libballboy VERSION 1.0.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

add_library(ballboy SHARED src/ballboy_c_api.cpp)
target_include_directories(ballboy PUBLIC include ../../core/include)
target_compile_options(ballboy PRIVATE -O3 -Wall -Wextra -Wno-unused-parameter)

enable_testing()
add_executable(test_ballboy_brain tests/test_ballboy_brain.cpp)
target_include_directories(test_ballboy_brain PRIVATE include ../../core/include)
target_link_libraries(test_ballboy_brain PRIVATE ballboy)
target_compile_options(test_ballboy_brain PRIVATE -O2 -Wall -Wextra)
add_test(NAME test_ballboy_brain COMMAND test_ballboy_brain)
