#  obsdet — Real-Time Obstacle Detection for the Visually Impaired

obsdet is an AI-powered iOS accessibility application that transforms an iPhone into a real-time obstacle detection aid for visually impaired users. Using ARKit, LiDAR depth sensing, Core Haptics, and SwiftUI, the app continuously measures obstacles directly ahead and communicates danger levels through intelligent vibration feedback.

The project is designed around an **eyes-free interaction model**, where users do not need to look at the screen. Instead, obstacle proximity is conveyed entirely through haptic intensity, cadence, and sharpness.

---

#  Key Features

##  Real-Time Obstacle Detection
- Detects obstacles continuously at approximately **60 FPS**
- Uses iPhone camera + ARKit world tracking
- Measures forward obstacle distance in real time

##  Multi-Tier Depth Sensing
Supports multiple depth acquisition methods depending on device hardware:

| Tier | API | Devices |
|------|------|------|
| 1 | `smoothedSceneDepth` | LiDAR-supported iPhones |
| 2 | `sceneDepth` | LiDAR-supported iPhones |
| 3 | Feature-point raycasting fallback | Any ARKit-capable iPhone |

This allows the app to work even on non-LiDAR devices.

---

##  Intelligent Haptic Feedback System
The app communicates obstacle danger using Core Haptics.

### Feedback Mapping

| Proximity | Distance | Feedback |
|---|---|---|
| 🔴 NEAR | < 1m | Strong sharp vibration |
| 🟠 MID | 1m – 2.5m | Softer rounded pulse |
| 🟡 FAR | 2.5m – 5m | Visual only |
| 🟢 CLEAR | > 5m | No feedback |

### Smart Haptic Design
- Different vibration textures for different danger levels
- Throttled pulse intervals to reduce fatigue
- Faster pulses for immediate danger
- Silent mode when path is clear

---

##  Optimized Depth Processing
The application processes the center region of the ARKit depth map in real time.

### Features
- Central ROI depth scanning
- Asymmetric Exponential Moving Average smoothing
- Fast obstacle release detection
- Reduced jitter and flickering
- Efficient depth-map sampling

---

##  Native iOS Experience
Built entirely using Apple technologies:

- Swift 5.9
- SwiftUI
- ARKit
- RealityKit
- Core Haptics
- Combine
- UIKit interoperability

---

#  Architecture

obsdet follows a lightweight real-time architecture optimized for mobile performance.

```text
ARSession
   ↓
ARFrame (60 FPS)
   ↓
Depth Extraction
   ↓
ObstacleDetector
   ↓
EMA Smoothing
   ↓
Proximity Classification
   ↓
HUD + Haptic Feedback
```

---

# 📂 Project Structure

```bash
obsdet/
├── obsdet-ios/
│   ├── AR/
│   │   ├── ARViewContainer.swift
│   │   └── ObstacleDetector.swift
│   │
│   ├── UI/
│   │   ├── HUDOverlay.swift
│   │   ├── DistanceRingView.swift
│   │   ├── ProximityPill.swift
│   │   └── StatusPanel.swift
│   │
│   ├── Services/
│   │   └── HapticManager.swift
│   │
│   ├── ContentView.swift
│   └── ObsDetApp.swift
│
├── obsdet.xcodeproj
├── convert_yolo.py
├── generate_ios_graphs.py
├── yolov8n.mlpackage
├── yolov8n.pt
├── battery_ios.png
├── energy_ios.png
├── performance_ios.png
├── project.yml
└── README.md
```

---

#  Tech Stack

## iOS Development
- Swift 5.9
- SwiftUI
- UIKit
- Combine

## Apple Frameworks
- ARKit
- RealityKit
- Core Haptics
- CoreVideo
- QuartzCore

## AI / ML
- YOLOv8
- CoreML
- PyTorch

## Tools
- XcodeGen
- Xcode 15+
- Git & GitHub

---

#  Core Technical Concepts

## 🔹 ARKit World Tracking
Uses `ARWorldTrackingConfiguration` for:
- 6DoF motion tracking
- Scene depth estimation
- Scene reconstruction
- LiDAR integration

---

## 🔹 Depth Map Processing
The app scans the center portion of the depth map:

```swift
for y in stride(from: y0, to: y1, by: 2) {
    for x in stride(from: x0, to: x1, by: 2) {
        ...
    }
}
```

This enables efficient real-time obstacle measurement.

---

## 🔹 Asymmetric EMA Smoothing

The app smooths noisy depth data using:

```swift
let alpha = raw > smoothedDistance
    ? alphaRelease
    : alphaEngage
```

### Benefits
- Smooth obstacle approach
- Fast path-clear response
- Reduced jitter

---

## 🔹 Core Haptics Engine

Custom vibration patterns are generated dynamically using:

```swift
CHHapticEvent(
    eventType: .hapticTransient
)
```

Each proximity band has:
- Different intensity
- Different sharpness
- Different pulse cadence

---

#  Accessibility Impact

obsdet is designed specifically for visually impaired users.

## Problems Solved
 Detects upper-body obstacles  
 Provides earlier warnings than a white cane  
 No screen interaction required  
 Fully on-device processing  
 Affordable alternative to expensive hardware  

---

#  Performance Goals

| Metric | Target |
|---|---|
| FPS | ~60 FPS |
| Platform | iOS 16+ |
| Orientation | Portrait |
| Processing | Fully On-device |
| Latency | Real-time |

---

#  Included Analysis

The repository includes:
- Battery consumption graphs
- Energy usage analysis
- Performance benchmarks

### Screenshots

#### Performance Analysis
![Performance](performance_ios.png)

#### Battery Analysis
![Battery](battery_ios.png)

#### Energy Consumption
![Energy](energy_ios.png)

---

#  Installation

## Clone Repository

```bash
git clone https://github.com/Adi485455/OBSDT.git
```

## Open in Xcode

```bash
open obsdet.xcodeproj
```

## Run Application

1. Select iPhone device/simulator
2. Build & Run

```bash
Cmd + R
```

---

#  Future Improvements

- Spoken obstacle cues
- Spatial audio guidance
- Multi-zone obstacle detection
- Vision object classification
- Thermal optimization
- User settings panel
- Telemetry dashboard
- Multi-language support

---

#  Author

## Aditya Turkunde

- GitHub: https://github.com/Adi485455
- LinkedIn: https://www.linkedin.com/in/aditya-turkunde-872707372/

---

#  Support

If you found this project useful, consider giving it a ⭐ on GitHub!

---

