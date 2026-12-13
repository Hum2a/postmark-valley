#!/usr/bin/env python3
"""Turn captured frames (tools/social_clips.gd) into GIF + MP4 (#123).
Usage: python3 tools/make_social_clips.py /tmp/postmark-clips
Writes docs/social-clips/<clip>.gif (480px wide) and <clip>.mp4 (960x540).
"""
import glob
import os
import subprocess
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "docs", "social-clips")


def main(frames_root):
    os.makedirs(OUT, exist_ok=True)
    for clip_dir in sorted(glob.glob(os.path.join(frames_root, "*"))):
        clip = os.path.basename(clip_dir)
        frames = sorted(glob.glob(os.path.join(clip_dir, "frame_*.png")))
        assert len(frames) >= 12, f"{clip}: only {len(frames)} frames"
        gif_frames = []
        for path in frames:
            im = Image.open(path).convert("RGB")
            im.thumbnail((480, 270))
            gif_frames.append(im)
        gif_path = os.path.join(OUT, clip + ".gif")
        gif_frames[0].save(gif_path, save_all=True, append_images=gif_frames[1:],
                           duration=83, loop=0, optimize=True)
        mp4_path = os.path.join(OUT, clip + ".mp4")
        subprocess.run(["ffmpeg", "-y", "-framerate", "12", "-i",
                        os.path.join(clip_dir, "frame_%03d.png"),
                        "-vf", "scale=960:540", "-c:v", "libx264",
                        "-pix_fmt", "yuv420p", "-r", "24", mp4_path],
                       check=True, capture_output=True)
        print(clip, len(frames), "frames ->", gif_path, mp4_path)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "/tmp/postmark-clips")
