#!/usr/bin/env python3
"""Check a universal Greenfall playtest ZIP on the export host before sharing it.

A successful export can still contain a partial second Mach-O slice if a
temporary file hit the disk limit. macOS launch and Gatekeeper checks still
require a Mac. Only reads ZIP members, never extracts or runs a binary.
"""
import argparse
import hashlib
import plistlib
import struct
import zipfile

CPUS = {0x01000007: "Intel", 0x0100000C: "Apple silicon"}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def check_slices(binary):
    magic, count = struct.unpack_from(">II", binary)
    require((magic, count) == (0xCAFEBABE, 2), "Expected Godot universal Mach-O")
    found = set()
    last_end = 8 + 20 * count
    slices = struct.iter_unpack(">5I", binary[8:last_end])
    for cpu, _, offset, size, _ in sorted(slices, key=lambda row: row[2]):
        require(cpu in CPUS and cpu not in found, "Unexpected or duplicate CPU")
        name = CPUS[cpu]
        found.add(cpu)
        require(last_end <= offset and size >= 32 and offset + size <= len(binary),
                f"{name} executable truncated or overlapping")
        last_end = offset + size
        header, inner_cpu = struct.unpack_from("<II", binary, offset)
        require((header, inner_cpu) == (0xFEEDFACF, cpu), f"Bad {name} header")


def check(path):
    with zipfile.ZipFile(path) as game:
        suffix = "Greenfall.app/Contents/Info.plist"
        matches = [n for n in game.namelist() if n == suffix or n.endswith("/" + suffix)]
        require(len(matches) == 1, "Expected one Greenfall.app")
        contents = matches[0].removesuffix("Info.plist")
        info = plistlib.loads(game.read(matches[0]))
        require(info["CFBundleIdentifier"] == "com.greenfall.game", "Wrong app identifier")
        exe = game.getinfo(contents + "MacOS/" + info["CFBundleExecutable"])
        require((exe.external_attr >> 16) & 0o111, "Executable permission missing")
        check_slices(game.read(exe))
        resources = plistlib.loads(game.read(contents + "_CodeSignature/CodeResources"))
        pack = "Resources/Greenfall.pck"
        expected = resources["files2"][pack]["hash2"]
        with game.open(contents + pack) as data:
            actual = hashlib.file_digest(data, "sha256").digest()
        require(actual == expected, "Game data differs from the signed resource list")
        print("Verified both CPU slices and bundled game data", actual.hex())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("zip")
    check(parser.parse_args().zip)
