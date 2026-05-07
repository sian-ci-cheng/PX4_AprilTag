# AprilTag SITL 模擬使用手冊

本手冊說明如何在 PX4 Gazebo SITL 模擬中使用 AprilTag（tag36h11 家族）。

---

## 目錄

1. [前提條件](#前提條件)
2. [快速開始](#快速開始)
3. [setup_apriltag_sim.sh 詳解](#setup_apriltag_simsh-詳解)
4. [啟動模擬](#啟動模擬)
5. [自訂 Tag ID 與尺寸](#自訂-tag-id-與尺寸)
6. [檔案結構](#檔案結構)
7. [常見問題](#常見問題)

---

## 前提條件

### 系統需求

- PX4-Autopilot 已完整編譯（`make px4_sitl`）
- Gazebo Garden 或更新版本
- Python 3.8+

### Python 套件

```bash
pip install opencv-contrib-python
```

> **注意**：必須安裝 `opencv-contrib-python`（含 ArUco 模組），而非單純的 `opencv-python`。

### 驗證安裝

```bash
python3 -c "import cv2; cv2.aruco.getPredefinedDictionary(cv2.aruco.DICT_APRILTAG_36h11); print('OK')"
```

---

## 快速開始

```bash
# 1. 進入 PX4 根目錄
cd ~/PX4-Autopilot

# 2. 執行設定腳本（使用預設值：Tag ID=0，尺寸=0.6m）
./Tools/simulation/gz/setup_apriltag_sim.sh

# 3. 啟動模擬
make px4_sitl gz_x500_mono_cam_apriltag
```

---

## setup_apriltag_sim.sh 詳解

### 用法

```bash
./Tools/simulation/gz/setup_apriltag_sim.sh [TAG_ID] [SIZE_M]
```

| 參數 | 型別 | 預設值 | 說明 |
|------|------|--------|------|
| `TAG_ID` | 整數 | `0` | tag36h11 的 ID 編號（0–586） |
| `SIZE_M` | 浮點數 | `0.6` | 標籤實體尺寸（公尺） |

### 執行步驟

腳本依序執行以下四個步驟：

**[1/4] 檢查相依套件**
確認 `opencv-contrib-python` 已安裝且支援 ArUco/AprilTag。

**[2/4] 產生 AprilTag PNG**
使用 OpenCV 產生 2000×2000 px 的 RGBA PNG 檔，含 10% 白色 quiet zone（留白區域）。相容 OpenCV 4.5.x（舊 API）與 4.7+（新 API）。

**[3/4] 建立 Gazebo 模型檔案**
- `models/apriltag/model.config` — Gazebo 模型元資料
- `models/apriltag/model.sdf` — 靜態平面模型定義

**[4/4] 建立世界 SDF 檔**
- `worlds/apriltag.sdf` — 包含 AprilTag 模型的完整世界定義

> **實作細節**：世界 SDF 將模型**內聯（inline）**嵌入，不使用 `<include><uri>model://...</uri></include>`，並以 `file://` 絕對路徑指定貼圖。這可繞過 `GZ_SIM_RESOURCE_PATH` 未設定時 `model://` URI 解析失敗的問題。

---

## 啟動模擬

每次更改 Tag ID 或尺寸後，**必須重新執行設定腳本**，再重新編譯並啟動模擬。

```bash
# 設定腳本（若已執行過可跳過）
./Tools/simulation/gz/setup_apriltag_sim.sh

# 啟動模擬（會自動編譯）
make px4_sitl gz_x500_mono_cam_apriltag
```

模擬啟動後，AprilTag 會顯示在世界原點（0, 0, 0），距地面 1 mm 高，水平放置朝上。

### 機體與相機

`gz_x500_mono_cam_apriltag` 目標使用：

- **機體**：`x500_mono_cam`（X500 四軸，搭載向下單目相機）
- **世界**：`apriltag`

---

## 自訂 Tag ID 與尺寸

### 範例：使用 Tag ID 5，尺寸 0.4m

```bash
./Tools/simulation/gz/setup_apriltag_sim.sh 5 0.4
make px4_sitl gz_x500_mono_cam_apriltag
```

### 注意事項

- 修改 `TAG_SIZE_M` 後，模型 SDF 和世界 SDF 的 `<size>` 欄位會同步更新。
- PNG 圖片永遠以 2000×2000 px 產生，實際物理尺寸由 SDF 的 `<size>` 決定。
- 若要在同一次模擬中使用多個標籤，需手動擴充世界 SDF（目前腳本僅支援單一標籤）。

---

## 檔案結構

執行腳本後，會建立或覆寫以下檔案：

```
Tools/simulation/gz/
├── setup_apriltag_sim.sh        # 本設定腳本
├── models/
│   └── apriltag/
│       ├── apriltag.png         # 產生的 AprilTag 貼圖
│       ├── model.config         # Gazebo 模型元資料
│       └── model.sdf            # 靜態平面模型（使用 model:// URI）
└── worlds/
    └── apriltag.sdf             # 完整世界定義（內聯模型 + file:// 貼圖路徑）
```

---

## 常見問題

### `make` 目標找不到

```
ninja: error: unknown target 'gz_x500_mono_cam__apriltag'
```

**原因**：目標名稱使用了雙底線 `__`。
**修正**：使用單底線：`gz_x500_mono_cam_apriltag`。

---

### Gazebo 找不到模型

```
[Err] Could not find model.config or manifest.xml in [/usr/share/apriltag]
```

**原因**：`GZ_SIM_RESOURCE_PATH` 未設定，Gazebo 回退至系統路徑。
**修正**：確認使用的是本腳本產生的 `worlds/apriltag.sdf`（已使用內聯模型與 `file://` 貼圖），而非舊版以 `<include>` 引用的版本。若問題持續，先手動 source 環境變數：

```bash
source build/px4_sitl_default/rootfs/gz_env.sh
make px4_sitl gz_x500_mono_cam_apriltag
```

---

### `opencv-contrib-python` 安裝問題

```
ERROR: cv2.aruco (AprilTag support) not available.
```

**修正**：

```bash
pip uninstall opencv-python opencv-contrib-python -y
pip install opencv-contrib-python
```

---

### 貼圖不顯示（標籤呈白色平面）

**可能原因**：`file://` 絕對路徑在腳本執行後被移動。
**修正**：重新執行設定腳本以更新路徑，不要手動移動 PNG 檔。

---

### 重新產生標籤後需要重建

修改任何參數後需完整重建：

```bash
./Tools/simulation/gz/setup_apriltag_sim.sh [TAG_ID] [SIZE_M]
rm -rf build/
make px4_sitl gz_x500_mono_cam_apriltag
```

若僅更換貼圖（相同尺寸），通常**不需要** `rm -rf build/`，直接重新 `make` 即可。
