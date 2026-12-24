"""F42 Figure 1. Render saved summaries locally without reading participant files."""

import argparse
import csv
import math
import os
from pathlib import Path
import pypdfium2 as pdfium
import reportlab
from reportlab.lib.colors import HexColor
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas


def require(test, message):
    if not test:
        raise ValueError(message)


def read_rows(source):
    if source.is_dir():
        source = source / "ladder_marginals.csv"
    require(source.suffix.lower() == ".csv", "Expected a CSV or results directory.")
    with source.open(encoding="utf-8-sig", newline="") as stream:
        reader = csv.DictReader(stream)
        fields = reader.fieldnames or []
        require(fields and len(fields) == len(set(fields)), "Check column names.")
        rows = list(reader)
    require(rows and all(None not in row and None not in row.values() for row in rows),
            "Empty or malformed CSV.")
    require(all(row.get("study", "F42") == "F42" for row in rows),
            "Input belongs to another study.")
    return select_rows(set(fields), rows)


def select_rows(fields, rows):
    needed = {"step", "numerator", "denominator", "percent"}
    require(needed <= fields, "Missing a count, denominator, percentage or step.")
    if {"item", "domain"} <= fields:
        rows = [r for r in rows if r["domain"] == "all" and r["item"] == "s3aqm4a"]
    elif {"key", "study"} <= fields:
        rows = [r for r in rows if r["key"] == "s3aqm4a_" + r["step"]]
    else:
        require(fields == needed, "Use the reviewed current-placement file.")

    rows = sorted(rows, key=lambda row: int(row["step"]))
    require([int(r["step"]) for r in rows] == list(range(1, 11)),
            "Each current ladder step must appear exactly once.")
    denominators = {int(r["denominator"]) for r in rows}
    require(len(denominators) == 1, "Expected one common denominator.")
    total = denominators.pop()
    require(total > 0 and sum(int(r["numerator"]) for r in rows) == total,
            "The counts do not reconcile with the supplied denominator.")

    data = []
    for row in rows:
        n, pct = int(row["numerator"]), float(row["percent"])
        require(n >= 0 and math.isfinite(pct) and abs(pct - 100 * n / total) < 1e-10,
                "Use the saved, unrounded proportions and their original counts.")
        require(pct <= 25, "A bar exceeds the manuscript axis.")
        data.append((n, pct))
    return data


def render(data, dest):
    fonts = Path(reportlab.__file__).parent / "fonts"
    for name, file in [("Regular", "Vera.ttf"), ("Bold", "VeraBd.ttf")]:
        pdfmetrics.registerFont(TTFont(name, str(fonts / file)))
    width, height, dpi = 119 * 72 / 25.4, 196, 1200
    pdf_path = dest / "Figure_1.pdf"
    c = canvas.Canvas(str(pdf_path), pagesize=(width, height),
                      initialFontName="Regular", initialFontSize=9, invariant=1)
    c.setTitle("Figure 1")
    c.setAuthor("")
    c.setCreator("ReportLab")
    ink, accent, rule, grey = "#132D3F", "#085F73", "#B5C5CF", "#355265"

    def label(x, y, text, size=9, bold=False, align="left"):
        face = "Bold" if bold else "Regular"
        c.setFont(face, size)
        c.setFillColor(HexColor(ink))
        span = pdfmetrics.stringWidth(str(text), face, size)
        if align == "right":
            x -= span
        if align == "centre":
            x -= span / 2
        require(x >= 0 and x + span <= width + 0.001, "Text outside plotting area.")
        c.drawString(x, y, str(text))

    def line(x1, y1, x2, y2, colour=rule, weight=0.6):
        c.setStrokeColor(HexColor(colour))
        c.setLineWidth(weight)
        c.line(x1, y1, x2, y2)

    label(30, 184, "Respondents (%)", 8.5, True)
    for tick in range(0, 26, 5):
        base = 32 + 5.25 * tick
        line(30, base, 334, base, grey if tick == 0 else rule, 0.65 if tick == 0 else 0.45)
        label(23, base - 3, tick, 8.5, False, "right")
    for i, (n, pct) in enumerate(data):
        x = 46 + 30.2 * i
        c.setFillColor(HexColor(accent))
        c.rect(x - 10.4, 32, 20.8, pct * 5.25, stroke=0, fill=1)
        c.setFillColor(HexColor("#FFFFFF"))
        c.rect(x - 10.9, 34.4 + pct * 5.25, 21.8, 9.3, stroke=0, fill=1)
        label(x, 36 + pct * 5.25, n, 8, True, "centre")
        label(x, 19, i + 1, 8.4, False, "centre")
    label(182, 4, "Current ladder step", 8.5, True, "centre")

    c.showPage()
    c.save()
    with pdfium.PdfDocument(pdf_path) as pdf:
        page = pdf[0]
        bitmap = page.render(scale=dpi / 72)
        image = bitmap.to_pil().convert("RGB")
        image.save(dest / "Figure_1.png", dpi=(dpi, dpi), optimize=True)
        bitmap.close()
        page.close()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path, help="Local plot CSV or completed results directory")
    parser.add_argument("output", type=Path, help="New private directory outside the repository")
    args = parser.parse_args()
    try:
        os.umask(0o077)
        dest = args.output.resolve()
        require(not dest.is_relative_to(Path(__file__).resolve().parent),
                "Choose an output directory outside this code folder.")
        data = read_rows(args.input)
        dest.mkdir(mode=0o700, parents=True, exist_ok=False)
        render(data, dest)
    except FileExistsError:
        parser.error("Choose a new output directory. Existing files are never replaced.")
    except (ValueError, KeyError, OSError, csv.Error) as exc:
        parser.error(str(exc))
    print("Created Figure_1.pdf and Figure_1.png in the private output directory.")


if __name__ == "__main__":
    main()
