/*
 * Cartographer Android - JNI接口实现
 * 实现Java/Kotlin与Cartographer C++库的桥接
 */

#include "cartographer_jni.h"

#include <memory>
#include <string>
#include <vector>

#include "cartographer/common/configuration_file_resolver.h"
#include "cartographer/mapping/map_builder.h"
#include "cartographer/mapping/map_builder_interface.h"
#include "cartographer/sensor/imu_data.h"
#include "cartographer/sensor/timed_point_cloud_data.h"
#include "cartographer/transform/rigid_transform.h"

// Cartographer对象包装器
struct CartographerWrapper {
    std::unique_ptr<cartographer::mapping::MapBuilderInterface> map_builder;
    std::unique_ptr<cartographer::common::ConfigurationFileResolver> file_resolver;
    std::string config_directory;
};

// 辅助函数：Java String -> C++ std::string
std::string jstring_to_string(JNIEnv* env, jstring jstr) {
    if (!jstr) return "";

    const char* chars = env->GetStringUTFChars(jstr, nullptr);
    std::string result(chars);
    env->ReleaseStringUTFChars(jstr, chars);
    return result;
}

// 辅助函数：从句柄获取包装器
CartographerWrapper* get_wrapper(jlong handle) {
    return reinterpret_cast<CartographerWrapper*>(handle);
}

/*
 * 初始化Cartographer
 */
JNIEXPORT jlong JNICALL
Java_com_cartographer_slam_CartographerNative_nativeInit(
    JNIEnv* env,
    jobject thiz,
    jstring config_directory,
    jstring config_basename) {

    try {
        std::string config_dir = jstring_to_string(env, config_directory);
        std::string config_base = jstring_to_string(env, config_basename);

        LOGI("Initializing Cartographer");
        LOGI("Config directory: %s", config_dir.c_str());
        LOGI("Config basename: %s", config_base.c_str());

        // 创建包装器
        auto wrapper = std::make_unique<CartographerWrapper>();
        wrapper->config_directory = config_dir;

        // 创建配置文件解析器
        wrapper->file_resolver = std::make_unique<cartographer::common::ConfigurationFileResolver>(
            std::vector<std::string>{config_dir});

        // 读取配置
        const std::string config_content = wrapper->file_resolver->GetFileContentOrDie(config_base);

        // 创建MapBuilder
        cartographer::common::LuaParameterDictionary lua_parameter_dictionary(
            config_content, std::move(wrapper->file_resolver));

        auto map_builder_options = cartographer::mapping::CreateMapBuilderOptions(
            lua_parameter_dictionary.GetDictionary("map_builder").get());

        wrapper->map_builder = cartographer::mapping::CreateMapBuilder(map_builder_options);

        LOGI("Cartographer initialized successfully");

        return reinterpret_cast<jlong>(wrapper.release());

    } catch (const std::exception& e) {
        LOGE("Failed to initialize Cartographer: %s", e.what());
        return 0;
    }
}

/*
 * 开始新轨迹
 */
JNIEXPORT jint JNICALL
Java_com_cartographer_slam_CartographerNative_nativeStartTrajectory(
    JNIEnv* env,
    jobject thiz,
    jlong native_handle) {

    try {
        auto* wrapper = get_wrapper(native_handle);
        if (!wrapper) {
            LOGE("Invalid native handle");
            return -1;
        }

        // 创建轨迹配置
        // 注：这里需要根据实际配置文件调整
        std::set<cartographer::mapping::TrajectoryBuilderInterface::SensorId> sensor_ids;
        sensor_ids.insert({"rangefinder", cartographer::mapping::TrajectoryBuilderInterface::SensorId::SensorType::RANGE});
        sensor_ids.insert({"imu", cartographer::mapping::TrajectoryBuilderInterface::SensorId::SensorType::IMU});

        // 读取轨迹配置
        const std::string trajectory_config = wrapper->file_resolver->GetFileContentOrDie("trajectory_builder.lua");
        cartographer::common::LuaParameterDictionary trajectory_lua(trajectory_config, nullptr);

        auto trajectory_options = cartographer::mapping::CreateTrajectoryBuilderOptions(
            trajectory_lua.GetDictionary("trajectory_builder").get());

        int trajectory_id = wrapper->map_builder->AddTrajectoryBuilder(
            sensor_ids,
            trajectory_options,
            nullptr);  // local_slam_result_callback

        LOGI("Started trajectory with ID: %d", trajectory_id);
        return trajectory_id;

    } catch (const std::exception& e) {
        LOGE("Failed to start trajectory: %s", e.what());
        return -1;
    }
}

/*
 * 添加激光雷达数据
 */
JNIEXPORT void JNICALL
Java_com_cartographer_slam_CartographerNative_nativeAddRangefinderData(
    JNIEnv* env,
    jobject thiz,
    jlong native_handle,
    jint trajectory_id,
    jlong timestamp_ns,
    jfloatArray ranges,
    jfloatArray angles) {

    try {
        auto* wrapper = get_wrapper(native_handle);
        if (!wrapper) {
            LOGE("Invalid native handle");
            return;
        }

        // 获取数组数据
        jsize num_points = env->GetArrayLength(ranges);
        jfloat* range_data = env->GetFloatArrayElements(ranges, nullptr);
        jfloat* angle_data = env->GetFloatArrayElements(angles, nullptr);

        // 构建点云
        cartographer::sensor::TimedPointCloudData point_cloud_data;
        point_cloud_data.time = cartographer::common::FromUniversal(timestamp_ns / 1000);
        point_cloud_data.origin = Eigen::Vector3f::Zero();

        for (int i = 0; i < num_points; i++) {
            float range = range_data[i];
            float angle = angle_data[i];

            // 过滤无效点
            if (range > 0.1f && range < 30.0f) {
                Eigen::Vector3f point(
                    range * std::cos(angle),
                    range * std::sin(angle),
                    0.0f
                );
                point_cloud_data.ranges.push_back({point, 0.0f});
            }
        }

        // 发送到Cartographer
        wrapper->map_builder->GetTrajectoryBuilder(trajectory_id)
            ->AddSensorData("rangefinder", point_cloud_data);

        // 释放数组
        env->ReleaseFloatArrayElements(ranges, range_data, JNI_ABORT);
        env->ReleaseFloatArrayElements(angles, angle_data, JNI_ABORT);

        LOGD("Added rangefinder data: %d points at time %lld", num_points, timestamp_ns);

    } catch (const std::exception& e) {
        LOGE("Failed to add rangefinder data: %s", e.what());
    }
}

/*
 * 添加IMU数据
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
    jfloat angular_velocity_z) {

    try {
        auto* wrapper = get_wrapper(native_handle);
        if (!wrapper) {
            LOGE("Invalid native handle");
            return;
        }

        // 创建IMU数据
        cartographer::sensor::ImuData imu_data{
            cartographer::common::FromUniversal(timestamp_ns / 1000),
            Eigen::Vector3d(linear_acceleration_x, linear_acceleration_y, linear_acceleration_z),
            Eigen::Vector3d(angular_velocity_x, angular_velocity_y, angular_velocity_z)
        };

        // 发送到Cartographer
        wrapper->map_builder->GetTrajectoryBuilder(trajectory_id)
            ->AddSensorData("imu", imu_data);

        LOGD("Added IMU data at time %lld", timestamp_ns);

    } catch (const std::exception& e) {
        LOGE("Failed to add IMU data: %s", e.what());
    }
}

/*
 * 获取当前位姿
 * 返回: [x, y, z, qw, qx, qy, qz] (位置 + 四元数)
 */
JNIEXPORT jdoubleArray JNICALL
Java_com_cartographer_slam_CartographerNative_nativeGetPose(
    JNIEnv* env,
    jobject thiz,
    jlong native_handle,
    jint trajectory_id) {

    try {
        auto* wrapper = get_wrapper(native_handle);
        if (!wrapper) {
            LOGE("Invalid native handle");
            return nullptr;
        }

        // 获取位姿图
        auto pose_graph = wrapper->map_builder->pose_graph();
        auto trajectory_data = pose_graph->GetTrajectoryData();

        auto it = trajectory_data.find(trajectory_id);
        if (it == trajectory_data.end()) {
            LOGW("Trajectory %d not found", trajectory_id);
            return nullptr;
        }

        // 获取最新位姿
        // 注：实际实现中可能需要从TrajectoryNodes获取
        // 这里简化为返回零位姿
        cartographer::transform::Rigid3d pose = cartographer::transform::Rigid3d::Identity();

        // 创建返回数组 [x, y, z, qw, qx, qy, qz]
        jdoubleArray result = env->NewDoubleArray(7);
        jdouble pose_data[7];

        pose_data[0] = pose.translation().x();
        pose_data[1] = pose.translation().y();
        pose_data[2] = pose.translation().z();
        pose_data[3] = pose.rotation().w();
        pose_data[4] = pose.rotation().x();
        pose_data[5] = pose.rotation().y();
        pose_data[6] = pose.rotation().z();

        env->SetDoubleArrayRegion(result, 0, 7, pose_data);
        return result;

    } catch (const std::exception& e) {
        LOGE("Failed to get pose: %s", e.what());
        return nullptr;
    }
}

/*
 * 结束轨迹
 */
JNIEXPORT void JNICALL
Java_com_cartographer_slam_CartographerNative_nativeFinishTrajectory(
    JNIEnv* env,
    jobject thiz,
    jlong native_handle,
    jint trajectory_id) {

    try {
        auto* wrapper = get_wrapper(native_handle);
        if (!wrapper) {
            LOGE("Invalid native handle");
            return;
        }

        wrapper->map_builder->FinishTrajectory(trajectory_id);
        LOGI("Finished trajectory %d", trajectory_id);

    } catch (const std::exception& e) {
        LOGE("Failed to finish trajectory: %s", e.what());
    }
}

/*
 * 销毁Cartographer实例
 */
JNIEXPORT void JNICALL
Java_com_cartographer_slam_CartographerNative_nativeDestroy(
    JNIEnv* env,
    jobject thiz,
    jlong native_handle) {

    try {
        auto* wrapper = get_wrapper(native_handle);
        if (wrapper) {
            LOGI("Destroying Cartographer instance");
            delete wrapper;
        }
    } catch (const std::exception& e) {
        LOGE("Failed to destroy: %s", e.what());
    }
}
