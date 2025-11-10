package com.cartographer.demo

import android.Manifest
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Bundle
import android.os.Environment
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat
import com.cartographer.slam.CartographerNative
import com.cartographer.slam.Pose2D
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.io.File
import kotlin.math.cos
import kotlin.math.sin

class MainActivity : ComponentActivity(), SensorEventListener {

    private lateinit var cartographer: CartographerNative
    private lateinit var sensorManager: SensorManager
    private var accelerometer: Sensor? = null
    private var gyroscope: Sensor? = null

    private var isInitialized by mutableStateOf(false)
    private var currentPose by mutableStateOf<Pose2D?>(null)
    private var statusMessage by mutableStateOf("未初始化")

    private val requestPermissionLauncher = registerForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { isGranted ->
        if (isGranted) {
            initializeCartographer()
        } else {
            statusMessage = "需要存储权限"
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        cartographer = CartographerNative()
        sensorManager = getSystemService(SENSOR_SERVICE) as SensorManager
        accelerometer = sensorManager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        gyroscope = sensorManager.getDefaultSensor(Sensor.TYPE_GYROSCOPE)

        setContent {
            MaterialTheme {
                CartographerDemoScreen()
            }
        }

        checkPermissionsAndInit()
    }

    private fun checkPermissionsAndInit() {
        when {
            ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.WRITE_EXTERNAL_STORAGE
            ) == PackageManager.PERMISSION_GRANTED -> {
                initializeCartographer()
            }
            else -> {
                requestPermissionLauncher.launch(Manifest.permission.WRITE_EXTERNAL_STORAGE)
            }
        }
    }

    private fun initializeCartographer() {
        try {
            // 创建配置文件目录
            val configDir = File(getExternalFilesDir(null), "cartographer")
            if (!configDir.exists()) {
                configDir.mkdirs()
                // 这里需要从assets复制配置文件
                copyAssets("config", configDir)
            }

            // 初始化Cartographer
            val success = cartographer.initialize(
                configDir.absolutePath,
                "android_2d.lua"
            )

            if (success) {
                val trajectoryId = cartographer.startTrajectory()
                if (trajectoryId >= 0) {
                    isInitialized = true
                    statusMessage = "已初始化 (轨迹ID: $trajectoryId)"

                    // 启动传感器
                    startSensors()

                    // 启动位姿更新
                    startPoseUpdates()
                } else {
                    statusMessage = "启动轨迹失败"
                }
            } else {
                statusMessage = "初始化失败"
            }
        } catch (e: Exception) {
            statusMessage = "错误: ${e.message}"
            e.printStackTrace()
        }
    }

    private fun startSensors() {
        accelerometer?.let {
            sensorManager.registerListener(
                this,
                it,
                SensorManager.SENSOR_DELAY_GAME
            )
        }
        gyroscope?.let {
            sensorManager.registerListener(
                this,
                it,
                SensorManager.SENSOR_DELAY_GAME
            )
        }
    }

    private fun startPoseUpdates() {
        // 在协程中定期更新位姿
        lifecycleScope.launch {
            while (isInitialized) {
                currentPose = cartographer.getCurrentPose()?.to2D()
                delay(100) // 10Hz更新率
            }
        }
    }

    private fun copyAssets(assetDir: String, targetDir: File) {
        try {
            val files = assets.list(assetDir) ?: return
            for (file in files) {
                val assetPath = "$assetDir/$file"
                val targetFile = File(targetDir, file)
                assets.open(assetPath).use { input ->
                    targetFile.outputStream().use { output ->
                        input.copyTo(output)
                    }
                }
            }
        } catch (e: Exception) {
            e.printStackTrace()
        }
    }

    override fun onSensorChanged(event: SensorEvent) {
        if (!isInitialized) return

        val timestamp = System.nanoTime()
        val values = event.values

        when (event.sensor.type) {
            Sensor.TYPE_ACCELEROMETER -> {
                cartographer.addImuData(
                    timestamp,
                    linearAcceleration = floatArrayOf(values[0], values[1], values[2]),
                    angularVelocity = floatArrayOf(0f, 0f, 0f)
                )
            }
            Sensor.TYPE_GYROSCOPE -> {
                cartographer.addImuData(
                    timestamp,
                    linearAcceleration = floatArrayOf(0f, 0f, 0f),
                    angularVelocity = floatArrayOf(values[0], values[1], values[2])
                )
            }
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {
        // 不需要处理
    }

    override fun onDestroy() {
        super.onDestroy()
        sensorManager.unregisterListener(this)
        cartographer.finishTrajectory()
        cartographer.destroy()
    }

    @Composable
    fun CartographerDemoScreen() {
        Scaffold(
            topBar = {
                TopAppBar(
                    title = { Text("Cartographer Demo") }
                )
            }
        ) { paddingValues ->
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(paddingValues)
                    .padding(16.dp),
                horizontalAlignment = Alignment.CenterHorizontally
            ) {
                // 状态显示
                Card(
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Column(modifier = Modifier.padding(16.dp)) {
                        Text("状态: $statusMessage", style = MaterialTheme.typography.bodyLarge)
                        Spacer(modifier = Modifier.height(8.dp))
                        currentPose?.let { pose ->
                            Text("位姿:", style = MaterialTheme.typography.titleMedium)
                            Text("X: %.3f m".format(pose.x))
                            Text("Y: %.3f m".format(pose.y))
                            Text("θ: %.2f°".format(Math.toDegrees(pose.theta)))
                        }
                    }
                }

                Spacer(modifier = Modifier.height(16.dp))

                // 简单的2D可视化
                Card(
                    modifier = Modifier
                        .fillMaxWidth()
                        .weight(1f)
                ) {
                    Canvas(modifier = Modifier.fillMaxSize()) {
                        drawCartographerView(currentPose)
                    }
                }
            }
        }
    }

    private fun DrawScope.drawCartographerView(pose: Pose2D?) {
        val centerX = size.width / 2
        val centerY = size.height / 2
        val scale = 50f // 50像素 = 1米

        // 绘制网格
        drawLine(
            color = Color.Gray,
            start = Offset(0f, centerY),
            end = Offset(size.width, centerY),
            strokeWidth = 1f
        )
        drawLine(
            color = Color.Gray,
            start = Offset(centerX, 0f),
            end = Offset(centerX, size.height),
            strokeWidth = 1f
        )

        // 绘制机器人位姿
        pose?.let {
            val x = centerX + (it.x * scale).toFloat()
            val y = centerY - (it.y * scale).toFloat()

            // 机器人位置
            drawCircle(
                color = Color.Blue,
                radius = 10f,
                center = Offset(x, y)
            )

            // 方向指示
            val arrowLength = 20f
            val endX = x + arrowLength * cos(it.theta).toFloat()
            val endY = y - arrowLength * sin(it.theta).toFloat()

            drawLine(
                color = Color.Red,
                start = Offset(x, y),
                end = Offset(endX, endY),
                strokeWidth = 3f
            )
        }
    }
}
