"""Desktop test helper for people/hand occlusion: runs the same MediaPipe people-segmentation model
the Android plugin uses on the computer's webcam, and streams the mask plus the camera frame to the
running app (PeopleSegmenter's desktop backend) over UDP on localhost.

    pip install mediapipe opencv-python
    python tools/webcam_segmenter.py                      # stream to the app (start it with --webcam)
    python tools/webcam_segmenter.py --snapshot out.png   # save frame | mask | composite, then exit

Packet (little endian): b"PSEG", u16 mask_w, u16 mask_h, u32 jpeg_len, mask bytes (u8, 255 = person),
then a JPEG of the frame. Both cover the same field of view.
"""
import argparse
import pathlib
import socket
import struct
import sys
import time

import cv2
import mediapipe as mp
import numpy as np
from mediapipe.tasks import python as mp_tasks
from mediapipe.tasks.python import vision

ROOT = pathlib.Path(__file__).resolve().parent.parent
MODELS = ROOT / "android_plugins" / "people_segmenter" / "src" / "main" / "assets"
MASK_LONG_SIDE = 256          # same input size as the phone (PeopleSegmenter.PROBE_LONG_SIDE)
JPEG_LONG_SIDE = 480
MAX_UDP = 65000


def make_segmenter(model: pathlib.Path) -> vision.ImageSegmenter:
    options = vision.ImageSegmenterOptions(
        base_options=mp_tasks.BaseOptions(model_asset_path=str(model)),
        running_mode=vision.RunningMode.VIDEO,
        output_confidence_masks=True,
        output_category_mask=False)
    return vision.ImageSegmenter.create_from_options(options)


def person_mask(segmenter: vision.ImageSegmenter, rgb: np.ndarray, timestamp_ms: int) -> np.ndarray:
    """u8 mask (255 = person) at the size of rgb."""
    result = segmenter.segment_for_video(mp.Image(image_format=mp.ImageFormat.SRGB, data=rgb), timestamp_ms)
    masks = result.confidence_masks
    if len(masks) == 1:          # selfie_segmenter: one channel = person confidence
        person = masks[0].numpy_view()
    else:                        # multi-class models: channel 0 = background
        person = 1.0 - masks[0].numpy_view()
    return (np.clip(person, 0.0, 1.0) * 255.0).astype(np.uint8).reshape(rgb.shape[:2])


def fit_long_side(image: np.ndarray, long_side: int) -> np.ndarray:
    h, w = image.shape[:2]
    scale = long_side / max(w, h)
    return cv2.resize(image, (max(1, round(w * scale)), max(1, round(h * scale))), interpolation=cv2.INTER_AREA)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--camera", type=int, default=0)
    parser.add_argument("--model", default="selfie_segmenter.tflite")
    parser.add_argument("--port", type=int, default=47431)
    parser.add_argument("--snapshot", help="save frame | mask | composite to this PNG and exit")
    parser.add_argument("--sheet", help="save 8 frames (frame | composite) spread over --wait seconds, then exit")
    parser.add_argument("--wait", type=float, default=20.0, help="snapshot: seconds to wait for a person")
    parser.add_argument("--min-coverage", type=float, default=0.04, help="snapshot: person fraction to accept")
    args = parser.parse_args()

    cap = cv2.VideoCapture(args.camera, cv2.CAP_DSHOW)
    if not cap.isOpened():
        print("webcam: cannot open camera", args.camera, file=sys.stderr)
        return 1
    segmenter = make_segmenter(MODELS / args.model)
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    start = time.monotonic()
    last_ts = -1
    frames = 0
    best = None
    sheet = []
    print("webcam: streaming to udp://127.0.0.1:%d with %s" % (args.port, args.model), flush=True)
    while True:
        ok, bgr = cap.read()
        if not ok:
            time.sleep(0.01)
            continue
        ts = int((time.monotonic() - start) * 1000.0)
        if ts <= last_ts:
            ts = last_ts + 1
        last_ts = ts
        small = fit_long_side(bgr, MASK_LONG_SIDE)
        t0 = time.perf_counter()
        mask = person_mask(segmenter, cv2.cvtColor(small, cv2.COLOR_BGR2RGB), ts)
        infer_ms = (time.perf_counter() - t0) * 1000.0
        frames += 1
        coverage = float((mask > 127).mean())

        if args.sheet:
            elapsed = time.monotonic() - start
            if elapsed >= len(sheet) * args.wait / 8.0 and len(sheet) < 8:
                sheet.append(composite_row(bgr, mask, 320))
                print("webcam: sheet %d/8 person %.0f%%" % (len(sheet), coverage * 100), flush=True)
            if len(sheet) == 8:
                cv2.imwrite(args.sheet, np.vstack([np.hstack(sheet[i:i + 2]) for i in range(0, 8, 2)]))
                print("webcam: saved", args.sheet, flush=True)
                return 0
            continue

        if args.snapshot:
            if best is None or coverage > best[0]:
                best = (coverage, bgr.copy(), mask.copy())
            elapsed = time.monotonic() - start
            if frames % 15 == 0:
                print("webcam: %.1fs person %.0f%% (%.0f ms/frame)" % (elapsed, coverage * 100, infer_ms), flush=True)
            if (coverage >= args.min_coverage and elapsed > 2.0) or elapsed > args.wait:
                _, frame, m = best
                save_snapshot(args.snapshot, frame, m)
                print("webcam: saved %s (person %.0f%%)" % (args.snapshot, best[0] * 100), flush=True)
                return 0
            continue

        h, w = mask.shape
        packet = b""
        for long_side, quality in ((JPEG_LONG_SIDE, 70), (360, 60), (256, 50)):   # must fit one datagram
            jpeg = cv2.imencode(".jpg", fit_long_side(bgr, long_side), [cv2.IMWRITE_JPEG_QUALITY, quality])[1].tobytes()
            packet = b"PSEG" + struct.pack("<HHI", w, h, len(jpeg)) + mask.tobytes() + jpeg
            if len(packet) <= MAX_UDP:
                break
        if len(packet) <= MAX_UDP:
            sock.sendto(packet, ("127.0.0.1", args.port))
        elif frames % 60 == 0:
            print("webcam: frame too large for UDP (%d bytes), skipped" % len(packet), flush=True)
        if frames % 60 == 0:
            print("webcam: %d frames, person %.0f%%, %.0f ms/frame" % (frames, coverage * 100, infer_ms), flush=True)


def composite_row(frame: np.ndarray, mask: np.ndarray, width: int) -> np.ndarray:
    """frame | person over a magenta stand-in for the planets, each `width` px wide."""
    frame = cv2.resize(frame, (width, round(frame.shape[0] * width / frame.shape[1])))
    h, w = frame.shape[:2]
    alpha = (cv2.resize(mask, (w, h)).astype(np.float32) / 255.0)[..., None]
    planet = np.zeros_like(frame)
    planet[:] = (200, 60, 200)
    return np.hstack([frame, (frame * alpha + planet * (1.0 - alpha)).astype(np.uint8)])


def save_snapshot(path: str, frame: np.ndarray, mask: np.ndarray) -> None:
    h, w = frame.shape[:2]
    big = cv2.resize(mask, (w, h), interpolation=cv2.INTER_LINEAR)
    mask_bgr = cv2.cvtColor(big, cv2.COLOR_GRAY2BGR)
    # Composite: what the app shows – the person in front of a magenta "planet" background.
    alpha = (big.astype(np.float32) / 255.0)[..., None]
    planet = np.zeros_like(frame)
    planet[:] = (200, 60, 200)
    composite = (frame * alpha + planet * (1.0 - alpha)).astype(np.uint8)
    cv2.imwrite(path, np.hstack([frame, mask_bgr, composite]))


if __name__ == "__main__":
    sys.exit(main())
