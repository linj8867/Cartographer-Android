cmake_minimum_required(VERSION 3.25)

project(cartographer-jni)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# Android特定配置
set(CMAKE_CXX_FLAGS "${CMAKE_CXX_FLAGS} -frtti -fexceptions -fPIC")
set(CMAKE_SHARED_LINKER_FLAGS "${CMAKE_SHARED_LINKER_FLAGS} -llog -landroid")

# 设置第三方库路径
set(THIRD_PARTY_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../third_party/install")

# 查找依赖
find_path(EIGEN3_INCLUDE_DIR
    NAMES Eigen/Core
    PATHS ${THIRD_PARTY_DIR}/eigen/include/eigen3
    NO_DEFAULT_PATH REQUIRED
)

find_path(CARTOGRAPHER_INCLUDE_DIR
    NAMES cartographer/mapping/map_builder.h
    PATHS ${CMAKE_CURRENT_SOURCE_DIR}/../cartographer
    NO_DEFAULT_PATH REQUIRED
)

find_library(CARTOGRAPHER_LIBRARY
    NAMES cartographer
    PATHS ${CMAKE_CURRENT_SOURCE_DIR}/libs/${ANDROID_ABI}
    NO_DEFAULT_PATH REQUIRED
)

# 包含目录
include_directories(
    ${CMAKE_CURRENT_SOURCE_DIR}/jni
    ${CARTOGRAPHER_INCLUDE_DIR}
    ${EIGEN3_INCLUDE_DIR}
    ${THIRD_PARTY_DIR}/protobuf/include
    ${THIRD_PARTY_DIR}/glog/include
    ${THIRD_PARTY_DIR}/ceres/include
    ${THIRD_PARTY_DIR}/boost/include
    ${THIRD_PARTY_DIR}/lua/include
)

# 源文件
set(JNI_SOURCES
    jni/cartographer_jni.cpp
)

# 创建JNI共享库
add_library(cartographer-jni SHARED ${JNI_SOURCES})

# 链接库
target_link_libraries(cartographer-jni
    ${CARTOGRAPHER_LIBRARY}
    ${THIRD_PARTY_DIR}/protobuf/lib/libprotobuf.a
    ${THIRD_PARTY_DIR}/glog/lib/libglog.a
    ${THIRD_PARTY_DIR}/ceres/lib/libceres.a
    ${THIRD_PARTY_DIR}/boost/lib/libboost_iostreams.a
    ${THIRD_PARTY_DIR}/lua/lib/liblua.a
    log
    android
)

# 安装规则
install(TARGETS cartographer-jni
    LIBRARY DESTINATION libs/${ANDROID_ABI}
)
