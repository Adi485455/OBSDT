"""
One-time conversion: YOLOv8n (PyTorch) → Core ML .mlpackage with NMS baked in,
so the output is directly usable by Vision's VNRecognizedObjectObservation.

Run this from the ios/ directory with a Python 3.11 (or 3.12) venv activated.
coremltools does NOT have prebuilt BlobWriter binaries for Python 3.13+ as of
April 2026 — 3.14 will fail at export time with `BlobWriter not loaded`.

    cd /Users/aditya/Documents/obsdet/ios
    /opt/homebrew/bin/python3.11 -m venv .venv
    source .venv/bin/activate
    pip install ultralytics coremltools
    python convert_yolo.py

It writes `yolov8n.mlpackage` next to this script. Drag that folder into the
Xcode project (check "Copy items if needed", add to the obsdet target) and
rebuild.
"""
import os
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUT = HERE / "yolov8n.mlpackage"


def main() -> int:
    try:
        from ultralytics import YOLO
    except ImportError:
        print("ERROR: ultralytics not installed. Run: pip install ultralytics coremltools")
        return 1

    # Download YOLOv8n weights on first run (~6 MB). The export then produces a
    # ~12 MB .mlpackage with integrated NMS, Vision-compatible metadata, and
    # float16 weights for the Neural Engine.
    model = YOLO("yolov8n.pt")

    exported = model.export(
        format="coreml",
        nms=True,         # bake NMS into the model so Vision sees object observations
        half=True,        # float16 — slightly smaller, same accuracy on NE
        imgsz=640,        # standard COCO training size
    )

    # Ultralytics writes the .mlpackage to the working dir with a generated name.
    # Move/rename it to a predictable location.
    exported_path = Path(exported)
    if exported_path.exists() and exported_path.resolve() != OUT.resolve():
        if OUT.exists():
            import shutil
            shutil.rmtree(OUT)
        exported_path.rename(OUT)

    print(f"\nDone: {OUT}")
    print("Drag this .mlpackage into Xcode (target: obsdet, Copy items if needed).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
