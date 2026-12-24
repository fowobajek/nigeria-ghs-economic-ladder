"""Export the private F42 Figure 1 PDF to a one-page, outlined vector EPS."""

import argparse
import ctypes as ct
from ctypes.util import find_library
import os
from pathlib import Path
from tempfile import TemporaryDirectory

import pymupdf


class Rect(ct.Structure):
    _fields_ = [(name, ct.c_double) for name in ("x", "y", "width", "height")]


def native(name):
    for lib in (find_library(name), f"/opt/homebrew/lib/lib{name}.dylib",
                f"/usr/local/lib/lib{name}.dylib"):
        if lib:
            try:
                return ct.CDLL(lib)
            except OSError:
                continue
    raise RuntimeError(f"Missing native library {name}. See README.md.")


def api(library, name, inputs, output=None):
    fn = getattr(library, name)
    fn.argtypes = inputs
    fn.restype = output
    return fn


def convert(source, dest):
    cairo = native("cairo")
    rsvg = native("rsvg-2")
    objects = native("gobject-2.0")
    d, p, s, i = ct.c_double, ct.c_void_p, ct.c_char_p, ct.c_int
    with pymupdf.open(source) as doc:
        if len(doc) != 1:
            raise ValueError("A one-page Figure_1.pdf is required.")
        page = doc[0]
        width, height = page.rect.width, page.rect.height
        svg = page.get_svg_image(text_as_path=True).encode()
    if b"<path" not in svg or b"<image" in svg or b"<text" in svg:
        raise ValueError("Expected outlined paths without raster layers.")

    create_handle = api(rsvg, "rsvg_handle_new_from_data", [s, ct.c_size_t, p], p)
    create_surface = api(cairo, "cairo_ps_surface_create", [s, d, d], p)
    draw = api(rsvg, "rsvg_handle_render_document", [p, p, ct.POINTER(Rect), p], i)
    release = api(objects, "g_object_unref", [p])
    handle = create_handle(svg, len(svg), None)
    if not handle:
        raise RuntimeError("Unable to read the vector graphic.")
    surface = ctx = None
    try:
        surface = create_surface(os.fsencode(dest), width, height)
        if not surface:
            raise RuntimeError("Unable to create the EPS surface.")
        api(cairo, "cairo_ps_surface_set_eps", [p, i])(surface, 1)
        ctx = api(cairo, "cairo_create", [p], p)(surface)
        view = Rect(0.0, 0.0, width, height)
        if not ctx or not draw(handle, ctx, ct.byref(view), None):
            raise RuntimeError("Vector rendering failed.")
        api(cairo, "cairo_show_page", [p])(ctx)
        api(cairo, "cairo_surface_finish", [p])(surface)
        if api(cairo, "cairo_surface_status", [p], i)(surface):
            raise RuntimeError("EPS export failed.")
    finally:
        if ctx:
            api(cairo, "cairo_destroy", [p])(ctx)
        if surface:
            api(cairo, "cairo_surface_destroy", [p])(surface)
        release(handle)
    eps = dest.read_bytes()
    if b"EPSF" not in eps[:50] or b"%%Pages: 1" not in eps or b"/ImageType" in eps:
        raise ValueError("Expected single-page vector EPS.")
    return eps


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("pdf", type=Path, help="Local Figure_1.pdf created by Figure_1.py")
    source = parser.parse_args().pdf.resolve()
    if source.suffix.lower() != ".pdf" or not source.is_file():
        parser.error("Provide the original Figure 1 PDF.")
    if source.is_relative_to(Path(__file__).resolve().parent):
        parser.error("Keep the PDF and EPS outside this code folder.")
    os.umask(0o077)
    output = source.with_suffix(".eps")
    if output.exists():
        parser.error("An EPS file already exists. Choose a new figure directory.")
    with TemporaryDirectory(dir=source.parent) as tmp:
        eps = convert(source, Path(tmp) / "figure.eps")
        with output.open("xb") as target:
            target.write(eps)
    print("EPS export complete. Text is preserved as vector outlines.")


if __name__ == "__main__":
    main()
