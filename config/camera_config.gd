extends RefCounted
## 固定斜 45° 正交相机参数。
## 相机只平移跟随，不旋转；偏航 45°、俯仰 -45°，正交投影。

const ORTHO_SIZE := 11.0
const ROTATION_DEGREES := Vector3(-45.0, 45.0, 0.0)
## 水平方向 10、10 与高度 14.142 对应俯仰 45°，方向正好沿相机视线。
const OFFSET := Vector3(10.0, 14.142, 10.0)
## 相机注视点在角色脚底上方 0.9 米，接近角色身体中部。
const TARGET_HEIGHT_OFFSET := 0.9
## 越大跟随越紧；8.0 对应约 0.125 秒的时间常数。
const FOLLOW_SMOOTHING := 8.0
const NEAR := 0.1
const FAR := 100.0
