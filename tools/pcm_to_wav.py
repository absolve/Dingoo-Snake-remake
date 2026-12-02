#!/usr/bin/env python3
"""
.pcm -> .wav 转换（无第三方依赖）

实测 .pcm 为无头（headerless）音频：16-bit 有符号、单声道、小端。
采样率在原始代码里未找到明确常量，按 16000 Hz 导出（可用 --rate 覆盖）。

用法:
    python pcm_to_wav.py <pcm-dir> <wav-dir> [--rate 16000]
"""
import os
import struct
import sys
import wave


def convert(src, dst, rate):
    raw = open(src, 'rb').read()
    # 保证 16-bit 对齐
    if len(raw) % 2:
        raw = raw[:-1]
    with wave.open(dst, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(raw)


def main():
    args = sys.argv[1:]
    rate = 16000
    if '--rate' in args:
        i = args.index('--rate')
        rate = int(args[i + 1])
        del args[i:i + 2]
    src_dir, out_dir = args[0], args[1]
    os.makedirs(out_dir, exist_ok=True)
    n = 0
    for name in sorted(os.listdir(src_dir)):
        if not name.lower().endswith('.pcm'):
            continue
        dst = os.path.join(out_dir, os.path.splitext(name)[0] + '.wav')
        convert(os.path.join(src_dir, name), dst, rate)
        n += 1
    print(f'converted {n} pcm -> {out_dir} @ {rate} Hz 16-bit mono')


if __name__ == '__main__':
    main()
