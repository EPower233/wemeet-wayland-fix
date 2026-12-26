#!/usr/bin/env python3
# Installed by wemeet-wayland-fix
# SPDX-License-Identifier: MIT
"""Run one meeting client with native KDE scaling and Mesa software GLX/EGL."""
import json
import os
from pathlib import Path
import platform
import random
import re
import shutil
import signal
import socket
import subprocess as sp
import sys
from contextlib import contextmanager


HOST_MESA_EGL = "/usr/share/glvnd/egl_vendor.d/50_mesa.json"


def screen():
    config = sp.check_output(["kscreen-doctor", "-j"], timeout=4)
    outputs = [o for o in json.loads(config)["outputs"] if o.get("enabled")]
    if len(outputs) != 1:
        raise ValueError("expected a single active KDE output")
    output = outputs[0]
    scale = float(output["scale"])
    size = output["size"]
    if not 1 <= scale <= 4:
        raise ValueError("unexpected desktop scale")
    return scale, (int(size["width"]), int(size["height"]))


def display_size(env):
    try:
        info = sp.check_output(["xdpyinfo"], env=dict(env, LC_ALL="C"),
                               stderr=sp.DEVNULL, timeout=5)
    except (OSError, sp.SubprocessError):
        return None
    dims = re.search(rb"dimensions:\s+(\d+)x(\d+)", info)
    return tuple(map(int, dims.groups())) if dims else None


def flatpak_mesa_egl():
    arch = platform.machine()
    if arch in ("x86_64", "aarch64"):
        return f"/usr/lib/{arch}-linux-gnu/GL/default/share/glvnd/egl_vendor.d/50_mesa.json"
    return None


def prepare_launch(command, base, scale):
    """Apply single-factor Qt scaling and force both GLX and EGL onto Mesa software.

    Wemeet's xcast video renderer uses EGL (EGLCore) on 24-bit X11 child windows.
    On NVIDIA GPUs, libglvnd selects 10_nvidia.json for EGL even when GLX uses Mesa,
    causing eglCreateWindowSurface to fail with EGL_BAD_CONFIG (0x3005) and leaving
    received screen shares black. Flatpak strips __EGL_VENDOR_LIBRARY_FILENAMES from
    the host environment, so Flatpak launches must receive it via --env=.
    """
    env = dict(base)
    env.update(
        QT_AUTO_SCREEN_SCALE_FACTOR="0",
        QT_FONT_DPI="96",
        QT_SCALE_FACTOR=str(scale),
        QT_SCALE_FACTOR_ROUNDING_POLICY="PassThrough",
        LIBGL_ALWAYS_SOFTWARE="1",
        __GLX_VENDOR_LIBRARY_NAME="mesa",
    )
    cmd = list(command)
    if len(cmd) >= 2 and Path(cmd[0]).name == "flatpak" and cmd[1] == "run":
        mesa = flatpak_mesa_egl()
        if mesa and not any(a.startswith("--env=__EGL_VENDOR_LIBRARY_FILENAMES=") for a in cmd[2:]):
            idx = 2
            while idx < len(cmd) and cmd[idx].startswith("-"):
                idx += 1
            cmd.insert(idx, f"--env=__EGL_VENDOR_LIBRARY_FILENAMES={mesa}")
    elif Path(HOST_MESA_EGL).is_file() and "__EGL_VENDOR_LIBRARY_FILENAMES" not in env:
        env["__EGL_VENDOR_LIBRARY_FILENAMES"] = HOST_MESA_EGL
    return cmd, env


@contextmanager
def reserve_display():
    # Reserve both transports before starting Xwayland. Never probe or change
    # resources on a display that could belong to another desktop session.
    for number in random.sample(range(32, 256), 12):
        path = Path(f"/tmp/.X11-unix/X{number}")
        if Path(f"/tmp/.X{number}-lock").exists():
            continue
        with socket.socket(socket.AF_UNIX) as local, socket.socket(socket.AF_UNIX) as abstract:
            try:
                abstract.bind("\0" + str(path))
                local.bind(str(path))
            except OSError:
                continue
            try:
                local.listen(64)
                abstract.listen(64)
                yield f":{number}", (local, abstract)
            finally:
                path.unlink(missing_ok=True)
            return
    raise OSError("no free X display")


def run(command):
    scale, expected = screen()
    if (os.environ.get("WEMEET_PRIVATE_DISPLAY") != "1"
            and display_size(os.environ) == expected):
        # System Xwayland already maps 1:1 physical pixels (XwaylandClientsScale=true).
        # Avoid xwayland-satellite's integer wp_viewport rounding blur while keeping
        # explicit single-factor Qt scaling and Mesa software GLX/EGL.
        cmd, env = prepare_launch(command, os.environ, scale)
        return sp.call(cmd, env=env)

    satellite = shutil.which("xwayland-satellite") or str(Path.home() / ".local/bin/xwayland-satellite")
    with reserve_display() as (display, listeners):
        fds = tuple(sock.fileno() for sock in listeners)
        args = [satellite, display, "-listenfd", str(fds[0]), "-listenfd", str(fds[1])]
        server_env = dict(os.environ, XWAYLAND_NO_GLAMOR="1", RUST_LOG="warn")
        server = sp.Popen(args, env=server_env, pass_fds=fds, stdin=sp.DEVNULL)
        try:
            for sock in listeners:
                sock.close()
            env = dict(os.environ, DISPLAY=display)
            if display_size(env) != expected:
                raise ValueError("private display does not match the monitor")
            # Satellite can report integer Wayland scale (e.g. 2) for a
            # fractional output. Apply exactly one scale factor in Qt.
            sp.run(["xrdb", "-nocpp", "-merge"], input=b"Xft.dpi: 96\n",
                   env=env, check=True, timeout=3)
            if server.poll() is not None:
                raise OSError("private Xwayland exited")
            # Keep the Wayland session and portal available to the share module.
            cmd, env = prepare_launch(command, env, scale)
            return sp.call(cmd, env=env)
        finally:
            server.terminate()
            try:
                server.wait(3)
            except sp.TimeoutExpired:
                server.kill()
                server.wait()


def main(command):
    if not command:
        return 2
    try:
        return run(command)
    except (OSError, ValueError, KeyError, TypeError, sp.SubprocessError) as exc:
        print(f"Using the system display: {exc}", file=sys.stderr)
        os.execvp(command[0], command)


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(143))
    sys.exit(main(sys.argv[1:]))
