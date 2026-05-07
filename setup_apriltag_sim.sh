#!/usr/bin/env bash
# setup_apriltag_sim.sh
# Generates an AprilTag (tag36h11) PNG and creates the Gazebo SITL model/world.
#
# Usage:
#   ./setup_apriltag_sim.sh [TAG_ID] [SIZE_M]
#
#   TAG_ID  : tag36h11 tag ID to generate (default: 0)
#   SIZE_M  : physical tag size in metres    (default: 0.6)
#
# After running, start simulation with:
#   make px4_sitl gz_x500_mono_cam_apriltag

set -euo pipefail

# ── Arguments ────────────────────────────────────────────────────────────────
TAG_ID="${1:-0}"
TAG_SIZE_M="${2:-0.6}"
IMG_SIZE=2000            # output PNG resolution (pixels)

# ── Paths ─────────────────────────────────────────────────────────────────────
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODEL_DIR="${SCRIPT_DIR}/models/apriltag"
WORLD_FILE="${SCRIPT_DIR}/worlds/apriltag.sdf"
PNG_PATH="${MODEL_DIR}/apriltag.png"

echo "=== AprilTag SITL Setup ==="
echo "  Family : tag36h11"
echo "  ID     : ${TAG_ID}"
echo "  Size   : ${TAG_SIZE_M} m × ${TAG_SIZE_M} m"
echo ""

# ── 1. Check Python / OpenCV ──────────────────────────────────────────────────
echo "[1/4] Checking dependencies..."
if ! python3 -c "import cv2, numpy" 2>/dev/null; then
    echo "ERROR: opencv-contrib-python not found."
    echo "       Install with: pip install opencv-contrib-python"
    exit 1
fi
if ! python3 -c "import cv2; cv2.aruco.getPredefinedDictionary(cv2.aruco.DICT_APRILTAG_36h11)" 2>/dev/null; then
    echo "ERROR: cv2.aruco (AprilTag support) not available."
    echo "       Install with: pip install opencv-contrib-python"
    exit 1
fi
echo "  Dependencies OK"

# ── 2. Generate AprilTag PNG ──────────────────────────────────────────────────
mkdir -p "${MODEL_DIR}"
echo "[2/4] Generating tag36h11 id=${TAG_ID} → ${PNG_PATH}"

python3 - "${TAG_ID}" "${IMG_SIZE}" "${PNG_PATH}" << 'PYEOF'
import sys
import numpy as np
import cv2

tag_id   = int(sys.argv[1])
img_size = int(sys.argv[2])
out_path = sys.argv[3]

aruco = cv2.aruco
d     = aruco.getPredefinedDictionary(aruco.DICT_APRILTAG_36h11)

# White quiet zone: 10 % each side
quiet = img_size // 10
inner = img_size - 2 * quiet

# Generate marker (old API: drawMarker; new API: generateImageMarker)
marker = np.zeros((inner, inner), dtype=np.uint8)
if hasattr(aruco, 'generateImageMarker'):
    marker = aruco.generateImageMarker(d, tag_id, inner)
else:
    aruco.drawMarker(d, tag_id, inner, marker, 1)

# Place on white canvas
canvas = np.full((img_size, img_size), 255, dtype=np.uint8)
canvas[quiet:quiet + inner, quiet:quiet + inner] = marker

# Save as RGBA PNG
rgba = cv2.cvtColor(canvas, cv2.COLOR_GRAY2BGRA)
cv2.imwrite(out_path, rgba)
print(f"  Saved {img_size}×{img_size} px → {out_path}")
PYEOF

# ── 3. Create model files ─────────────────────────────────────────────────────
echo "[3/4] Writing model files..."

cat > "${MODEL_DIR}/model.config" << EOF
<?xml version="1.0"?>
<model>
  <name>apriltag</name>
  <version>1.0</version>
  <sdf version="1.9">model.sdf</sdf>
  <description>AprilTag tag36h11 ID ${TAG_ID} (${TAG_SIZE_M} m)</description>
</model>
EOF

cat > "${MODEL_DIR}/model.sdf" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<sdf version='1.9'>
  <model name='apriltag'>
    <static>true</static>
    <pose>0 0 0.001 0 0 0</pose>
    <link name='base'>
      <visual name='base_visual'>
        <geometry>
          <plane>
            <normal>0 0 1</normal>
            <size>${TAG_SIZE_M} ${TAG_SIZE_M}</size>
          </plane>
        </geometry>
        <material>
          <diffuse>1 1 1 1</diffuse>
          <specular>0.4 0.4 0.4 1</specular>
          <pbr>
            <metal>
              <albedo_map>model://apriltag/apriltag.png</albedo_map>
            </metal>
          </pbr>
        </material>
      </visual>
    </link>
  </model>
</sdf>
EOF

# ── 4. Create world SDF ───────────────────────────────────────────────────────
echo "[4/4] Writing world: ${WORLD_FILE}"

# Use file:// absolute path for the texture so the world loads without
# requiring GZ_SIM_RESOURCE_PATH to be set (model:// can fail on first run).
cat > "${WORLD_FILE}" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<sdf version="1.9">
  <world name="apriltag">
    <physics type="ode">
      <max_step_size>0.004</max_step_size>
      <real_time_factor>1.0</real_time_factor>
      <real_time_update_rate>250</real_time_update_rate>
    </physics>
    <gravity>0 0 -9.8</gravity>
    <magnetic_field>6e-06 2.3e-05 -4.2e-05</magnetic_field>
    <atmosphere type="adiabatic"/>
    <scene>
      <grid>false</grid>
      <ambient>0.4 0.4 0.4 1</ambient>
      <background>0.7 0.7 0.7 1</background>
      <shadows>true</shadows>
    </scene>
    <model name="ground_plane">
      <static>true</static>
      <link name="link">
        <collision name="collision">
          <geometry>
            <plane>
              <normal>0 0 1</normal>
              <size>1 1</size>
            </plane>
          </geometry>
          <surface>
            <friction><ode/></friction>
            <bounce/>
            <contact/>
          </surface>
        </collision>
        <visual name="visual">
          <geometry>
            <plane>
              <normal>0 0 1</normal>
              <size>100 100</size>
            </plane>
          </geometry>
          <material>
            <ambient>0.8 0.8 0.8 0.5</ambient>
            <diffuse>0.8 0.8 0.8 0.5</diffuse>
            <specular>0.8 0.8 0.8 0.5</specular>
          </material>
        </visual>
        <pose>0 0 0 0 0 0</pose>
        <inertial>
          <pose>0 0 0 0 0 0</pose>
          <mass>1</mass>
          <inertia><ixx>1</ixx><ixy>0</ixy><ixz>0</ixz>
                   <iyy>1</iyy><iyz>0</iyz><izz>1</izz></inertia>
        </inertial>
        <enable_wind>false</enable_wind>
      </link>
      <pose>0 0 0 0 0 0</pose>
      <self_collide>false</self_collide>
    </model>
    <light name="sunUTC" type="directional">
      <pose>0 0 500 0 0 0</pose>
      <cast_shadows>true</cast_shadows>
      <intensity>1</intensity>
      <direction>0.001 0.625 -0.78</direction>
      <diffuse>0.904 0.904 0.904 1</diffuse>
      <specular>0.271 0.271 0.271 1</specular>
      <attenuation>
        <range>2000</range>
        <linear>0</linear>
        <constant>1</constant>
        <quadratic>0</quadratic>
      </attenuation>
      <spot><inner_angle>0</inner_angle><outer_angle>0</outer_angle><falloff>0</falloff></spot>
    </light>
    <spherical_coordinates>
      <surface_model>EARTH_WGS84</surface_model>
      <world_frame_orientation>ENU</world_frame_orientation>
      <latitude_deg>47.397971057728974</latitude_deg>
      <longitude_deg>8.546163739800146</longitude_deg>
      <elevation>0</elevation>
    </spherical_coordinates>

    <!-- AprilTag tag36h11 id=${TAG_ID}, ${TAG_SIZE_M}m × ${TAG_SIZE_M}m -->
    <!-- Texture uses file:// to bypass model:// URI resolution on first launch -->
    <model name='apriltag'>
      <static>true</static>
      <pose>0 0 0.001 0 0 0</pose>
      <link name='base'>
        <visual name='base_visual'>
          <geometry>
            <plane>
              <normal>0 0 1</normal>
              <size>${TAG_SIZE_M} ${TAG_SIZE_M}</size>
            </plane>
          </geometry>
          <material>
            <diffuse>1 1 1 1</diffuse>
            <specular>0.4 0.4 0.4 1</specular>
            <pbr>
              <metal>
                <albedo_map>file://${PNG_PATH}</albedo_map>
              </metal>
            </pbr>
          </material>
        </visual>
      </link>
    </model>
  </world>
</sdf>
EOF

# ── Done ──────────────────────────────────────────────────────────────────────
echo ""
echo "=== Done ==="
echo ""
echo "Files created:"
echo "  ${MODEL_DIR}/apriltag.png"
echo "  ${MODEL_DIR}/model.config"
echo "  ${MODEL_DIR}/model.sdf"
echo "  ${WORLD_FILE}"
echo ""
echo "Start simulation:"
echo "  cd $(dirname "${SCRIPT_DIR}")"
echo "  make px4_sitl gz_x500_mono_cam_apriltag"
