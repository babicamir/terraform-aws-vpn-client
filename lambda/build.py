"""Build lambda/connect_handler.zip reproducibly (same bytes on every OS).

Usage: python lambda/build.py          -> writes the zip
       python lambda/build.py --check  -> exits 1 if the committed zip is stale
"""
import hashlib
import io
import pathlib
import sys
import zipfile

HERE = pathlib.Path(__file__).resolve().parent
SOURCE = HERE / "index.py"
TARGET = HERE / "connect_handler.zip"


def build():
    source = SOURCE.read_bytes().replace(b"\r\n", b"\n")
    info = zipfile.ZipInfo("index.py", date_time=(1980, 1, 1, 0, 0, 0))
    info.compress_type = zipfile.ZIP_STORED
    info.create_system = 3
    info.external_attr = 0o644 << 16
    buffer = io.BytesIO()
    with zipfile.ZipFile(buffer, "w") as archive:
        archive.writestr(info, source)
    return buffer.getvalue()


if __name__ == "__main__":
    data = build()
    digest = hashlib.sha256(data).hexdigest()
    if "--check" in sys.argv:
        current = TARGET.read_bytes() if TARGET.exists() else b""
        if current != data:
            sys.exit("connect_handler.zip is stale: run python lambda/build.py")
        print("connect_handler.zip is up to date", digest)
    else:
        TARGET.write_bytes(data)
        print("wrote", TARGET.name, digest)
