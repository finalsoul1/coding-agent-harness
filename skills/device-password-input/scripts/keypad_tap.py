"""usage: keypad_tap.py sim <axe> <udid> | keypad_tap.py adb <serial>  (값은 stdin)

앱 자체 숫자 키패드는 배치가 매번 섞이므로 입력할 때마다 버튼 위치를 다시 찾는다.
iOS 네이티브 화면은 접근성 트리에서 찾고, 웹뷰처럼 트리에 없는 화면과 adb 는 스크린샷 OCR 로 찾는다.
"""
import json
import os
import pathlib
import subprocess
import sys
import tempfile
import time

HERE = pathlib.Path(__file__).resolve().parent
OCR_SRC = HERE / "ocr_digits.swift"
OCR_BIN = pathlib.Path.home() / ".cache" / "devpw" / "ocr_digits"


def run(args, **kw):
    return subprocess.run(args, capture_output=True, check=True, **kw)


def ocr_bin():
    if not OCR_BIN.exists() or OCR_BIN.stat().st_mtime < OCR_SRC.stat().st_mtime:
        OCR_BIN.parent.mkdir(parents=True, exist_ok=True)
        run(["swiftc", "-O", str(OCR_SRC), "-o", str(OCR_BIN)])
    return str(OCR_BIN)


def ocr_keys(png, width, height):
    # 키패드는 화면 아래쪽에 있으므로 위쪽의 안내 문구 숫자(「6자리」 등)는 제외한다.
    keys, seen, unknown = {}, set(), []
    found = [(d, float(x), float(y)) for d, x, y in (l.split() for l in run([ocr_bin(), png], text=True).stdout.splitlines())]
    # 안드로이드 내비게이션 바의 홈 버튼(○)을 0으로 읽은 적이 있다. 키패드 행 간격보다 멀리 떨어진 맨 위·아래 행은 버린다.
    rows = sorted({round(y, 2) for d, _, y in found if d != "?"})
    gaps = sorted(b - a for a, b in zip(rows, rows[1:]))
    if len(gaps) >= 2:
        limit = gaps[len(gaps) // 2] * 1.5
        while len(rows) > 2 and rows[-1] - rows[-2] > limit:
            rows.pop()
        while len(rows) > 2 and rows[1] - rows[0] > limit:
            rows.pop(0)
        found = [f for f in found if f[0] == "?" or rows[0] - 0.01 <= f[2] <= rows[-1] + 0.01]
    for d, x, y in found:
        if d == "?":
            unknown.append((round(x * width), round(y * height)))
            continue
        if d in seen:
            keys.pop(d, None)
            continue
        seen.add(d)
        keys[d] = (round(x * width), round(y * height))
    # 빠진 숫자가 하나이고 글자가 그려진 빈 칸도 하나일 때만 그 칸으로 본다. 그 밖에는 추측하지 않는다.
    missing = set("0123456789") - set(keys)
    if len(missing) == 1 and len(unknown) == 1:
        keys[missing.pop()] = unknown[0]
    return keys


def sim_keys(axe, udid):
    tree = json.loads(run([axe, "describe-ui", "--udid", udid], text=True).stdout)
    roots = tree if isinstance(tree, list) else [tree]
    keys = {}

    def walk(node):
        label = (node.get("AXLabel") or "").strip()
        if len(label) == 1 and label.isdigit():
            f = node["frame"]
            keys[label] = (round(f["x"] + f["width"] / 2), round(f["y"] + f["height"] / 2))
        for child in node.get("children", []):
            walk(child)

    for root in roots:
        walk(root)
    if len(keys) >= 10:
        return keys
    # 탭 좌표는 포인트 단위이므로 루트 프레임 크기를 기준으로 OCR 비율을 바꾼다.
    frame = roots[0]["frame"]
    with tempfile.TemporaryDirectory() as tmp:
        png = os.path.join(tmp, "s.png")
        run(["xcrun", "simctl", "io", udid, "screenshot", png])
        return ocr_keys(png, frame["width"], frame["height"])


def adb_keys(serial):
    with tempfile.TemporaryDirectory() as tmp:
        png = os.path.join(tmp, "s.png")
        pathlib.Path(png).write_bytes(run(["adb", "-s", serial, "exec-out", "screencap", "-p"]).stdout)
        size = run(["sips", "-g", "pixelWidth", "-g", "pixelHeight", png], text=True).stdout.split()
        return ocr_keys(png, int(size[size.index("pixelWidth:") + 1]), int(size[size.index("pixelHeight:") + 1]))


mode = sys.argv[1]
value = sys.stdin.read()
if mode == "sim":
    axe, udid = sys.argv[2], sys.argv[3]
    keys = sim_keys(axe, udid)
    tap = lambda x, y: run([axe, "tap", "-x", str(x), "-y", str(y), "--udid", udid])
else:
    serial = sys.argv[2]
    keys = adb_keys(serial)
    tap = lambda x, y: run(["adb", "-s", serial, "shell", "input", "tap", str(x), str(y)])

# 어느 숫자가 빠졌는지 출력하면 값의 일부가 드러나므로 개수만 알린다.
if set(value) - set(keys):
    sys.exit(f"키패드에서 숫자 버튼을 찾지 못함 (찾은 버튼 {len(keys)}개)")

for ch in value:
    tap(*keys[ch])
    time.sleep(0.15)
