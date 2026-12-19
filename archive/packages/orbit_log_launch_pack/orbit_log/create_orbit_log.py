"""Generate the ORBIT LOG launch assets and an original 38-second Shorts video.

Requirements: pillow, numpy, ffmpeg, Noto Sans CJK fonts.
Uses only original generated artwork and programmatically synthesized audio.
"""

from __future__ import annotations

import math
import shutil
import subprocess
import wave
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter


ROOT = Path(__file__).resolve().parent
ART_ROOT = ROOT.parent / "generated_images"
PROFILE = ART_ROOT / "exec-e7f2ed8a-a854-4c46-9bd6-6214255b13e3.png"
BANNER = ART_ROOT / "exec-d751fbc6-ad66-4e5a-ae3e-3c2ac359c6a2.png"
SOLAR = ART_ROOT / "exec-e1548fbf-df08-40b8-9098-9e8c28cde234.png"

FONT_BOLD = "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"
FONT_REG = "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"
W, H = 720, 1280
FPS, DURATION = 24, 38
WHITE = (242, 251, 255, 255)
CYAN = (111, 228, 255, 255)
MUTED = (173, 198, 213, 255)


def font(size: int, bold: bool = True) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(FONT_BOLD if bold else FONT_REG, size, index=1)


def fit_cover(im: Image.Image, size: tuple[int, int]) -> Image.Image:
    width, height = size
    scale = max(width / im.width, height / im.height)
    nw, nh = round(im.width * scale), round(im.height * scale)
    im = im.resize((nw, nh), Image.Resampling.LANCZOS)
    x, y = (nw - width) // 2, (nh - height) // 2
    return im.crop((x, y, x + width, y + height))


def text_center(draw: ImageDraw.ImageDraw, text: str, y: int, f: ImageFont.FreeTypeFont,
                color: tuple[int, int, int, int], stroke: int = 0) -> None:
    draw.text((W // 2, y), text, font=f, fill=color, anchor="mt", align="center",
              stroke_width=stroke, stroke_fill=(1, 9, 15, 220))


def brand_assets() -> None:
    img = Image.open(PROFILE).convert("RGB")
    fit_cover(img, (1024, 1024)).save(ROOT / "orbit_log_profile.png", optimize=True)

    base = fit_cover(Image.open(BANNER).convert("RGB"), (2560, 1440)).convert("RGBA")
    layer = Image.new("RGBA", base.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    # YouTube banner safe area: 1546x423 centered.
    d.rounded_rectangle((555, 544, 1940, 898), radius=32, fill=(0, 9, 20, 140))
    d.text((700, 598), "ORBIT LOG", font=font(122), fill=(241, 252, 255, 255),
           stroke_width=1, stroke_fill=(20, 68, 86, 150))
    d.line((700, 755, 1174, 755), fill=(82, 221, 252, 230), width=6)
    d.text((704, 782), "우주를 다시 바라보는 기록", font=font(39, False),
           fill=(197, 222, 233, 255))
    base = Image.alpha_composite(base, layer)
    base.convert("RGB").save(ROOT / "orbit_log_banner.jpg", quality=93, optimize=True)


def audio_wav() -> Path:
    sr = 24_000
    t = np.arange(int(DURATION * sr), dtype=np.float64) / sr
    # A slow analog-style synth bed with a subtle pulse; all audio is original.
    tune = (0.055 * np.sin(2 * np.pi * 55 * t)
            + 0.025 * np.sin(2 * np.pi * 82.41 * t + 0.5 * np.sin(2 * np.pi * 0.05 * t))
            + 0.016 * np.sin(2 * np.pi * 164.81 * t))
    pulse = (0.014 * np.sin(2 * np.pi * 440 * t + 0.3 * np.sin(2 * np.pi * .15 * t))
             * (0.5 + 0.5 * np.sin(2 * np.pi * .5 * t)))
    y = tune + pulse
    rng = np.random.default_rng(216)
    for beat in [0, 4.8, 9.1, 15.0, 21.1, 27.2, 33.4]:
        start = int(beat * sr)
        n = min(int(sr * 1.3), len(y) - start)
        if n <= 0:
            continue
        local = np.arange(n) / sr
        whoosh = (rng.standard_normal(n) * 0.055
                  * np.exp(-local * 3.6) * np.sin(np.pi * np.minimum(local / 0.8, 1)))
        sub = 0.11 * np.sin(2 * np.pi * (95 - 45 * local) * local) * np.exp(-local * 5)
        y[start:start+n] += whoosh + sub
    fadein = np.clip(t / 0.8, 0, 1)
    fadeout = np.clip((DURATION - t) / 2.0, 0, 1)
    y *= fadein * fadeout
    y = np.tanh(y * 3.5) * 0.60
    path = ROOT / "orbit_log_original_sound.wav"
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(sr)
        f.writeframes((np.clip(y, -1, 1) * 32767).astype("<i2").tobytes())
    return path


SCENES = [
    (0, 4.8, ["태양이 지금", "사라진다면?"], "물리적으로 불가능한 사고실험", None),
    (4.8, 9.1, ["지구는 즉시", "어두워질까?"], "우리는 변화를 바로 알 수 없다", None),
    (9.1, 15.0, ["8분 20초"], "태양빛이 지구까지 오는 시간", "08:20"),
    (15.0, 21.1, ["약 1억 5천만 km"], "빛도 이 거리를 건너는 데 시간이 걸린다", None),
    (21.1, 27.2, ["중력의 변화도", "늦게 도착한다"], "중력의 영향 역시 빛의 속도로 전파된다", None),
    (27.2, 33.4, ["우리가 보는 태양은", "8분 전의 태양"], "우주의 정보에는 언제나 이동 시간이 있다", None),
    (33.4, 38, ["ORBIT LOG"], "우주를 다시 바라보는 기록", "다음 기록에서 만나요"),
]


def make_overlay(index: int) -> Image.Image:
    _, _, lines, small, extra = SCENES[index]
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # Translucent gradient plate behind titles, aligned to eye-line.
    for y in range(370, 855, 4):
        proximity = abs(y - 593) / 250
        a = int(180 * max(0, 1 - proximity ** 1.8))
        d.rectangle((0, y, W, y + 4), fill=(2, 13, 24, a))
    title_size = 70 if index in (2, 6) else (57 if index == 3 else 53)
    if index == 3:
        title_size = 57
    if index == 2:
        title_size = 91
    if index == 6:
        title_size = 75
    title_font = font(title_size)
    y0 = 493 if len(lines) == 2 else 536
    for ln in lines:
        color = CYAN if (index == 2 or (index == 5 and ln.startswith("8분"))) else WHITE
        text_center(d, ln, y0, title_font, color, stroke=2)
        y0 += 86
    small_y = 717 if len(lines) == 2 else 695
    text_center(d, small, small_y, font(24, False), MUTED)
    if extra and index != 2:
        text_center(d, extra, 790, font(22, False), CYAN)
    if index == 2:
        d.rounded_rectangle((249, 763, 471, 823), radius=27,
                            fill=(4, 40, 55, 225), outline=(77, 215, 242, 190), width=2)
        text_center(d, "SUN → EARTH", 775, font(23), CYAN)
    return im


def base_background() -> Image.Image:
    # Very slow Ken Burns movement will be applied via a moving crop.
    im = fit_cover(Image.open(SOLAR).convert("RGB"), (785, 1400)).convert("RGBA")
    darken = Image.new("RGBA", im.size, (3, 8, 18, 30))
    return Image.alpha_composite(im, darken)


def frame_at(t: float, bg: Image.Image, overlays: list[Image.Image]) -> Image.Image:
    dx = int(24 + 13 * math.sin(t * 0.15))
    dy = int(20 + 15 * math.sin(t * 0.1))
    im = bg.crop((dx, dy, dx + W, dy + H))
    d = ImageDraw.Draw(im)
    # A nearly invisible vignette and vertical editorial guides.
    d.rectangle((0, 0, W, 150), fill=(3, 12, 23, 110))
    d.line((53, 134, 666, 134), fill=(78, 180, 206, 90), width=2)
    d.text((53, 64), "ORBIT  /  LOG", font=font(24), fill=WHITE)
    d.text((666, 71), "001", font=font(21), fill=CYAN, anchor="ra")
    # A moving data pulse in the middle distance.
    beam_y = 935 + int(7 * math.sin(t * 2))
    beam_x = int((t * 115) % (W + 160)) - 80
    d.line((48, beam_y, W - 48, beam_y), fill=(74, 184, 219, 42), width=1)
    d.ellipse((beam_x - 4, beam_y - 4, beam_x + 4, beam_y + 4), fill=(102, 234, 255, 180))
    # Crossfade each scene's carefully typeset translucent overlay.
    for i, (start, end, *_rest) in enumerate(SCENES):
        if start - 0.45 <= t < end + 0.45:
            fadein = min(1.0, max(0.0, (t - start + 0.15) / 0.55))
            fadeout = min(1.0, max(0.0, (end - t) / 0.55))
            opacity = min(fadein, fadeout)
            if opacity > 0:
                temp = overlays[i].copy()
                temp.putalpha(temp.getchannel("A").point(lambda a: int(a * opacity)))
                im = Image.alpha_composite(im, temp)
    d = ImageDraw.Draw(im)
    d.line((53, 1150, 666, 1150), fill=(62, 167, 198, 120), width=2)
    d.rectangle((53, 1147, 53 + round(613 * t / DURATION), 1153), fill=(91, 222, 250, 255))
    d.text((53, 1180), "SCIENCE / THOUGHT EXPERIMENT", font=font(17, False),
           fill=(181, 210, 220, 210))
    d.text((666, 1180), f"{max(0, DURATION - int(t)):02d}s", font=font(17),
           fill=(181, 210, 220, 210), anchor="ra")
    return im.convert("RGB")


def render_video(wav_path: Path) -> None:
    bg = base_background()
    overlays = [make_overlay(i) for i in range(len(SCENES))]
    video_path = ROOT / "orbit_log_001_sun_disappears.mp4"
    cmd = ["ffmpeg", "-hide_banner", "-loglevel", "warning", "-y",
           "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}",
           "-r", str(FPS), "-i", "-", "-i", str(wav_path),
           "-c:v", "libx264", "-preset", "veryfast", "-crf", "21",
           "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "128k",
           "-movflags", "+faststart", "-t", str(DURATION), str(video_path)]
    process = subprocess.Popen(cmd, stdin=subprocess.PIPE)
    try:
        assert process.stdin is not None
        for k in range(FPS * DURATION):
            f = frame_at(k / FPS, bg, overlays)
            process.stdin.write(np.asarray(f, dtype=np.uint8).tobytes())
            if k % (FPS * 5) == 0:
                print(f"Rendered {k // FPS:02d}/{DURATION}s", flush=True)
        process.stdin.close()
        rc = process.wait()
        if rc:
            raise RuntimeError(f"ffmpeg failed with {rc}")
    finally:
        if process.poll() is None:
            process.kill()
    print(video_path)


def thumbnail() -> None:
    im = fit_cover(Image.open(SOLAR).convert("RGB"), (1080, 1920)).convert("RGBA")
    layer = Image.new("RGBA", im.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.rounded_rectangle((38, 610, 1042, 1250), radius=38, fill=(0, 13, 25, 205))
    d.text((72, 698), "태양이 사라지면?", font=font(99), fill=(245, 253, 255, 255))
    d.text((75, 843), "8분 20초", font=font(155), fill=CYAN)
    d.text((74, 1080), "우주는 실시간이 아니다", font=font(55, False), fill=WHITE)
    d.text((72, 1172), "ORBIT LOG  ·  EP. 001", font=font(30), fill=MUTED)
    im = Image.alpha_composite(im, layer)
    im.convert("RGB").save(ROOT / "orbit_log_001_cover.jpg", quality=92, optimize=True)


if __name__ == "__main__":
    brand_assets()
    thumbnail()
    render_video(audio_wav())
