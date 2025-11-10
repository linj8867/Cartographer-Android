package com.cartographer.slam

/**
 * Cartographer SLAM Native Interface
 * 提供Kotlin到Native C++的接口封装
 */
class CartographerNative {

    private var nativeHandle: Long = 0
    private var currentTrajectoryId: Int = -1

    companion object {
        init {
            System.loadLibrary("cartographer-jni")
        }
    }

    /**
     * 初始化Cartographer
     * @param configDirectory 配置文件目录 (例如: /sdcard/cartographer/)
     * @param configBasename 配置文件名 (例如: android_2d.lua)
     * @return 是否成功
     */
    fun initialize(configDirectory: String, configBasename: String): Boolean {
        if (nativeHandle != 0L) {
            throw IllegalStateException("Cartographer already initialized")
        }

        nativeHandle = nativeInit(configDirectory, configBasename)
        return nativeHandle != 0L
    }

    /**
     * 开始新的轨迹
     * @return 轨迹ID，失败返回-1
     */
    fun startTrajectory(): Int {
        require(nativeHandle != 0L) { "Cartographer not initialized" }

        currentTrajectoryId = nativeStartTrajectory(nativeHandle)
        return currentTrajectoryId
    }

    /**
     * 添加激光雷达扫描数据
     * @param timestampNs 时间戳(纳秒)
     * @param ranges 距离数组(米)
     * @param angles 角度数组(弧度)
     */
    fun addRangefinderData(timestampNs: Long, ranges: FloatArray, angles: FloatArray) {
        require(nativeHandle != 0L) { "Cartographer not initialized" }
        require(currentTrajectoryId >= 0) { "No active trajectory" }
        require(ranges.size == angles.size) { "Ranges and angles must have same length" }

        nativeAddRangefinderData(nativeHandle, currentTrajectoryId, timestampNs, ranges, angles)
    }

    /**
     * 添加IMU数据
     * @param timestampNs 时间戳(纳秒)
     * @param linearAcceleration 线性加速度 [x, y, z] (m/s²)
     * @param angularVelocity 角速度 [x, y, z] (rad/s)
     */
    fun addImuData(
        timestampNs: Long,
        linearAcceleration: FloatArray,
        angularVelocity: FloatArray
    ) {
        require(nativeHandle != 0L) { "Cartographer not initialized" }
        require(currentTrajectoryId >= 0) { "No active trajectory" }
        require(linearAcceleration.size == 3) { "Linear acceleration must have 3 elements" }
        require(angularVelocity.size == 3) { "Angular velocity must have 3 elements" }

        nativeAddImuData(
            nativeHandle,
            currentTrajectoryId,
            timestampNs,
            linearAcceleration[0], linearAcceleration[1], linearAcceleration[2],
            angularVelocity[0], angularVelocity[1], angularVelocity[2]
        )
    }

    /**
     * 获取当前位姿
     * @return Pose3D对象，失败返回null
     */
    fun getCurrentPose(): Pose3D? {
        require(nativeHandle != 0L) { "Cartographer not initialized" }
        if (currentTrajectoryId < 0) return null

        val poseArray = nativeGetPose(nativeHandle, currentTrajectoryId) ?: return null
        return Pose3D.fromArray(poseArray)
    }

    /**
     * 结束当前轨迹
     */
    fun finishTrajectory() {
        if (nativeHandle != 0L && currentTrajectoryId >= 0) {
            nativeFinishTrajectory(nativeHandle, currentTrajectoryId)
            currentTrajectoryId = -1
        }
    }

    /**
     * 销毁Cartographer实例
     */
    fun destroy() {
        if (nativeHandle != 0L) {
            nativeDestroy(nativeHandle)
            nativeHandle = 0
            currentTrajectoryId = -1
        }
    }

    // Native方法声明
    private external fun nativeInit(configDirectory: String, configBasename: String): Long
    private external fun nativeStartTrajectory(nativeHandle: Long): Int
    private external fun nativeAddRangefinderData(
        nativeHandle: Long,
        trajectoryId: Int,
        timestampNs: Long,
        ranges: FloatArray,
        angles: FloatArray
    )
    private external fun nativeAddImuData(
        nativeHandle: Long,
        trajectoryId: Int,
        timestampNs: Long,
        linearAccX: Float, linearAccY: Float, linearAccZ: Float,
        angularVelX: Float, angularVelY: Float, angularVelZ: Float
    )
    private external fun nativeGetPose(nativeHandle: Long, trajectoryId: Int): DoubleArray?
    private external fun nativeFinishTrajectory(nativeHandle: Long, trajectoryId: Int)
    private external fun nativeDestroy(nativeHandle: Long)
}

/**
 * 3D位姿数据类
 * @property position 位置 [x, y, z] (米)
 * @property orientation 方向四元数 [w, x, y, z]
 */
data class Pose3D(
    val position: Triple<Double, Double, Double>,
    val orientation: Quaternion
) {
    companion object {
        fun fromArray(array: DoubleArray): Pose3D {
            require(array.size == 7) { "Pose array must have 7 elements" }
            return Pose3D(
                position = Triple(array[0], array[1], array[2]),
                orientation = Quaternion(array[3], array[4], array[5], array[6])
            )
        }
    }

    /**
     * 转换为2D位姿 (仅x, y, yaw)
     */
    fun to2D(): Pose2D {
        val yaw = orientation.toEulerAngles().z
        return Pose2D(position.first, position.second, yaw)
    }
}

/**
 * 2D位姿数据类
 * @property x X坐标(米)
 * @property y Y坐标(米)
 * @property theta 航向角(弧度)
 */
data class Pose2D(
    val x: Double,
    val y: Double,
    val theta: Double
)

/**
 * 四元数
 */
data class Quaternion(
    val w: Double,
    val x: Double,
    val y: Double,
    val z: Double
) {
    /**
     * 转换为欧拉角 (roll, pitch, yaw)
     */
    fun toEulerAngles(): Triple<Double, Double, Double> {
        // Roll (x-axis rotation)
        val sinr_cosp = 2.0 * (w * x + y * z)
        val cosr_cosp = 1.0 - 2.0 * (x * x + y * y)
        val roll = Math.atan2(sinr_cosp, cosr_cosp)

        // Pitch (y-axis rotation)
        val sinp = 2.0 * (w * y - z * x)
        val pitch = if (Math.abs(sinp) >= 1.0)
            Math.copySign(Math.PI / 2, sinp) // use 90 degrees if out of range
        else
            Math.asin(sinp)

        // Yaw (z-axis rotation)
        val siny_cosp = 2.0 * (w * z + x * y)
        val cosy_cosp = 1.0 - 2.0 * (y * y + z * z)
        val yaw = Math.atan2(siny_cosp, cosy_cosp)

        return Triple(roll, pitch, yaw)
    }
}
