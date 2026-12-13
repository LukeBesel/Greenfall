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


def check_code_pages(image, name, info, manifest):
    """Verify the Godot ad hoc signature's SHA-256 code and resource slots."""
    ncmds, cmd_size = struct.unpack_from("<II", image, 16)
    cursor, end = 32, 32 + cmd_size
    require(end <= len(image), f"{name} load commands truncated")
    for _ in range(ncmds):
        require(cursor + 8 <= end, f"{name} invalid load command")
        command, length = struct.unpack_from("<II", image, cursor)
        require(8 <= length <= end - cursor, f"{name} invalid load command size")
        if command == 0x1D:  # LC_CODE_SIGNATURE
            require(length == 16, f"{name} bad signature command")
            offset, size = struct.unpack_from("<II", image, cursor + 8)
            break
        cursor += length
    else:
        raise ValueError(f"{name} missing code signature")
    require(end <= offset and size >= 12 and offset + size <= len(image),
            f"{name} truncated signature")
    signature = image[offset:offset + size]
    magic, total, entries = struct.unpack_from(">III", signature)
    require(magic == 0xFADE0CC0 and 12 + entries * 8 <= total <= size,
            f"{name} invalid signature index")
    for kind, start in struct.iter_unpack(">II", signature[12:12 + entries * 8]):
        if kind not in (0, 0x1000):
            continue
        require(start + 40 <= total, f"{name} truncated CodeDirectory")
        cd = signature[start:total]
        magic, length, _, _, hashes, _, special, count, limit, width, algorithm, _, shift = (
            struct.unpack_from(">9I4B", cd))
        require(magic == 0xFADE0C02 and length <= len(cd), f"{name} bad CodeDirectory")
        if algorithm != 2:
            continue
        page = 1 << shift
        require(width == 32 and limit == offset and 0 < shift <= 16
                and count == (limit + page - 1) // page and special >= 3
                and hashes >= 40 + special * width and hashes + count * width <= length,
                f"{name} invalid code page layout")

        def verify(index, data, label):
            at = hashes + index * width
            require(hashlib.sha256(data).digest() == cd[at:at + width],
                    f"{name} signed {label} changed")

        verify(-1, info, "Info.plist")
        verify(-3, manifest, "CodeResources")
        for i in range(count):
            verify(i, image[i * page:min((i + 1) * page, limit)], f"page {i}")
        return
    raise ValueError(f"{name} missing SHA-256 CodeDirectory")


def check_slices(binary, info, manifest):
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
        check_code_pages(memoryview(binary)[offset:last_end], name, info, manifest)


def check(path):
    with zipfile.ZipFile(path) as game:
        suffix = "Greenfall.app/Contents/Info.plist"
        matches = [n for n in game.namelist() if n == suffix or n.endswith("/" + suffix)]
        require(len(matches) == 1, "Expected one Greenfall.app")
        contents = matches[0].removesuffix("Info.plist")
        info_data = game.read(matches[0])
        info = plistlib.loads(info_data)
        require(info["CFBundleIdentifier"] == "com.greenfall.game", "Wrong app identifier")
        exe = game.getinfo(contents + "MacOS/" + info["CFBundleExecutable"])
        require((exe.external_attr >> 16) & 0o111, "Executable permission missing")
        manifest = game.read(contents + "_CodeSignature/CodeResources")
        check_slices(game.read(exe), info_data, manifest)
        files = plistlib.loads(manifest)["files2"]
        pack = "Resources/Greenfall.pck"
        require(pack in files, "Missing game data in signed resource list")
        for path, entry in files.items():
            with game.open(contents + path) as data:
                actual = hashlib.file_digest(data, "sha256").digest()
            require(actual == entry["hash2"], f"Signed resource changed: {path}")
        print("Verified both CPU slices, code pages and signed resources", files[pack]["hash2"].hex())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("zip")
    check(parser.parse_args().zip)
