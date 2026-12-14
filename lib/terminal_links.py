#!/usr/bin/env python3

"""Utilities for clickable terminal output using OSC 8 hyperlinks."""

import os
import re
import sys


_CONTROL_CHARS = re.compile(r"[\x00-\x1f\x7f]")


def supports_hyperlinks(stream=None):
    """Return whether the current terminal is likely to support OSC 8."""
    if stream is None:
        stream = sys.stdout

    if not stream.isatty() or os.environ.get("TERM") == "dumb":
        return False

    setting = os.environ.get("PODDEV_HYPERLINKS")
    if setting == "1":
        return True
    if setting == "0":
        return False

    if os.environ.get("WT_SESSION"):
        return True

    term_program = os.environ.get("TERM_PROGRAM", "").lower()
    if term_program in {"wezterm", "iterm.app", "kitty"}:
        return True

    try:
        vte_version = int(os.environ.get("VTE_VERSION", "0"))
    except ValueError:
        vte_version = 0

    return vte_version >= 5000


def terminal_link(url, label, stream=None):
    """Return an OSC 8 hyperlink, falling back to the visible label."""
    url = str(url)
    label = str(label)

    # Prevent terminal control-sequence injection through configured values.
    if _CONTROL_CHARS.search(url) or _CONTROL_CHARS.search(label):
        return label

    if not supports_hyperlinks(stream):
        return label

    return f"\033]8;;{url}\033\\{label}\033]8;;\033\\"
