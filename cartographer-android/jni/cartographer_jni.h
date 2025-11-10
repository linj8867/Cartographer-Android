/*
 * Cartographer Android - JNI接口头文件
 * 定义Java/Kotlin与C++之间的接口
 */

#ifndef CARTOGRAPHER_ANDROID_JNI_H
#define CARTOGRAPHER_ANDROID_JNI_H

#include <jni.h>
#include <android/log.h>

// Android日志宏
#define LOG_TAG "CartographerJNI"
#define LOGI(...) __android_log_print(ANDROID_LOG_INFO, LOG_TAG, __VA_ARGS__)
#define LOGD(...) __android_log_print(ANDROID_LOG_DEBUG, LOG_TAG, __VA_ARGS__)
#define LOGW(...) __android_log_print(ANDROID_LOG_WARN, LOG_TAG, __VA_ARGS__)
#define LOGE(...) __android_log_print(ANDROID_LOG_ERROR, LOG_TAG, __VA_ARGS__)

#ifdef __cplusplus
extern "C" {
#endif

/*
 * Class:     com_cartographer_slam_CartographerNative
 * Method:    nativeInit
 * Signature: (Ljava/lang/String;)J
 */
JNIEXPORT jlong JNICALL
Java_com_cartographer_slam_CartographerNative_nativeInit(
    JNIEnv* env,
    jobject thiz,
    jstring config_directory,
    jstring config_basename);

/*
 * Class:     com_cartographer_slam_CartographerNative
 * Method:    nativeStartTrajectory
 * Signature: (J)I
 */
JNIEXPORT jint JNICALL
Java_com_cartographer_slam_CartographerNative_nativeStartTrajectory(
    JNIEnv* env,
    jobject thiz,
    jlong native_handle);

/*
 * Class:     com_cartographer_slam_CartographerNative
 * Method:    nativeAddRangefinderData
 * Signature: (JIJ[F[F)V
 */
JNIEXPORT void JNICALL
Java_com_cartographer_slam_CartographerNative_nativeAddRangefinderData(
    JNIEnv* env,
    jobject thiz,
    jlong native_handle,
    jint trajectory_id,
    jlong timestamp_ns,
    jfloatArray ranges,
    jfloatArray angles);

/*
 * Class:     com_cartographer_slam_CartographerNative
 * Method:    nativeAddImuData
 * Signature: (JIJFFFFFF)V
 */
JNIEXPORT void JNICALL
Java_com_cartographer_slam_CartographerNative_nativeAddImuData(
    JNIEnv* env,
    jobject thiz,
    jlong native_handle,
    jint trajectory_id,
    jlong timestamp_ns,
    jfloat linear_acceleration_x,
    jfloat linear_acceleration_y,
    jfloat linear_acceleration_z,
    jfloat angular_velocity_x,
    jfloat angular_velocity_y,
    jfloat angular_velocity_z);

/*
 * Class:     com_cartographer_slam_CartographerNative
 * Method:    nativeGetPose
 * Signature: (JI)[D
 */
JNIEXPORT jdoubleArray JNICALL
Java_com_cartographer_slam_CartographerNative_nativeGetPose(
    JNIEnv* env,
    jobject thiz,
    jlong native_handle,
    jint trajectory_id);

/*
 * Class:     com_cartographer_slam_CartographerNative
 * Method:    nativeFinishTrajectory
 * Signature: (JI)V
 */
JNIEXPORT void JNICALL
Java_com_cartographer_slam_CartographerNative_nativeFinishTrajectory(
    JNIEnv* env,
    jobject thiz,
    jlong native_handle,
    jint trajectory_id);

/*
 * Class:     com_cartographer_slam_CartographerNative
 * Method:    nativeDestroy
 * Signature: (J)V
 */
JNIEXPORT void JNICALL
Java_com_cartographer_slam_CartographerNative_nativeDestroy(
    JNIEnv* env,
    jobject thiz,
    jlong native_handle);

#ifdef __cplusplus
}
#endif

#endif // CARTOGRAPHER_ANDROID_JNI_H
