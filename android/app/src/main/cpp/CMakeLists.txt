# libfourguard (Four 2.0): native signing-certificate + hook check, built for every ABI Flutter packages.
cmake_minimum_required(VERSION 3.18.1)
project(fourguard CXX)
add_library(fourguard SHARED fourguard.cpp)
target_compile_options(fourguard PRIVATE -O2 -fvisibility=hidden -fno-exceptions -fno-rtti)
target_link_options(fourguard PRIVATE -Wl,--gc-sections -s)
