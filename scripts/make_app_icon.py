#!/usr/bin/env python3
"""把 ZCode 桌面端图标转成 iOS AppIcon：1024x1024、无 alpha 通道。

用法：python3 scripts/make_app_icon.py <src.png> <out.png>
源图版权归 Z.ai（zai-org/ZCode，Apache-2.0），本脚本只做尺寸与 alpha 处理。
"""

import sys

from PIL import Image

SIZE = 1024


def edge_color(image: Image.Image) -> tuple[int, int, int]:
    """从图标上下边缘取一个不透明像素色，作为透明区域的底色。"""
    width, height = image.size
    pixels = image.load()
    probes = [(width // 2, y) for y in range(0, height // 3)]
    probes += [(width // 2, y) for y in range(height - 1, height * 2 // 3, -1)]
    for point in probes:
        pixel = pixels[point]
        if len(pixel) == 4 and pixel[3] > 200:
            return pixel[:3]
    return (255, 255, 255)


def main() -> int:
    if len(sys.argv) != 3:
        print("usage: make_app_icon.py <src.png> <out.png>")
        return 2

    source, target = sys.argv[1], sys.argv[2]
    image = Image.open(source).convert("RGBA")
    if image.size != (SIZE, SIZE):
        image = image.resize((SIZE, SIZE), Image.LANCZOS)

    fill = edge_color(image)
    canvas = Image.new("RGBA", image.size, (*fill, 255))
    canvas.alpha_composite(image)
    canvas.convert("RGB").save(target, "PNG")

    print(f"app icon -> {target} size={canvas.size} base_rgb={fill}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
