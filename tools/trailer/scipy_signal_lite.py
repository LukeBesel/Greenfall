"""The three scipy.signal calls the repo's composers use, on numpy alone.

This machine has no SciPy. install() only steps in when SciPy is missing, so a machine that has it
keeps using the real one. Filters run in the frequency domain with two seconds of padding, far longer
than any filter here rings, so the result matches the recursive filter to rounding error.
"""
import sys
import types
import numpy as np


def butter(order, freqs, btype="low", fs=2.0, output="sos"):
    assert order == 2 and output == "sos"
    kind = {"bandpass": "band", "band": "band", "lp": "low", "low": "low", "hp": "high", "high": "high"}[btype]
    return kind, np.atleast_1d(np.asarray(freqs, float)), float(fs)


def sosfilt(sos, x, axis=-1):
    kind, freqs, fs = sos
    x = np.asarray(x)
    n = x.shape[axis]
    size = fast_len(n + int(2 * fs))
    warp = lambda f: 2 * fs * np.tan(np.pi * f / fs)
    s = 1j * warp(np.minimum(np.fft.rfftfreq(size, 1 / fs), fs / 2 * (1 - 1e-9)))
    s[0] = 1e-6j
    if kind == "band":
        a, b = warp(freqs)
        p = (s * s + a * b) / ((b - a) * s)
    elif kind == "low":
        p = s / warp(freqs[0])
    else:
        p = warp(freqs[0]) / s
    h = 1 / (p * p + np.sqrt(2) * p + 1)
    shape = [1] * x.ndim
    shape[axis] = len(h)
    y = np.fft.irfft(np.fft.rfft(x, size, axis=axis) * h.reshape(shape), size, axis=axis)
    return np.take(y, np.arange(n), axis=axis).astype(x.dtype if x.dtype.kind == "f" else float)


def fast_len(n):
    best = 1 << int(np.ceil(np.log2(n)))
    for m in (3, 5, 9, 15):
        k = m << max(0, int(np.ceil(np.log2(n / m))))
        if n <= k < best:
            best = k
    return best


def oaconvolve(a, b):
    n = len(a) + len(b) - 1
    size = fast_len(n)
    return np.fft.irfft(np.fft.rfft(a, size) * np.fft.rfft(b, size), size)[:n].astype(np.result_type(a, b))


def install():
    try:
        import scipy.signal  # noqa: F401
        return "scipy"
    except ImportError:
        pkg, sig = types.ModuleType("scipy"), types.ModuleType("scipy.signal")
        sig.butter, sig.sosfilt, sig.oaconvolve = butter, sosfilt, oaconvolve
        pkg.signal = sig
        sys.modules["scipy"], sys.modules["scipy.signal"] = pkg, sig
        return "numpy stand-in"
