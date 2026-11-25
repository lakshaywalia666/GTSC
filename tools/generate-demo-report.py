"""Generate watermarked report fixtures for the offline app and local API."""
from pathlib import Path
from datetime import date
import json
import shutil
from reportlab.pdfgen import canvas
from reportlab.lib.colors import HexColor
from reportlab.lib.pagesizes import A4

root = Path(__file__).resolve().parent.parent
assets = root / 'customer_app' / 'assets' / 'demo'
private = root / 'backend' / 'storage' / 'app' / 'private' / 'demo'
private.mkdir(parents=True, exist_ok=True)

for record in json.loads((assets / 'reports.json').read_text(encoding='utf-8-sig')):
    output = assets / (record['number'] + '.pdf')
    w, h = A4
    c = canvas.Canvas(str(output), pagesize=A4)
    c.setTitle('GTSC demonstration report - not a laboratory certificate')
    c.setAuthor('GTSC demo')
    c.setFillColor(HexColor('#f8f7f3')); c.rect(0, 0, w, h, fill=1, stroke=0)
    c.setStrokeColor(HexColor('#c2b18a')); c.rect(32, 32, w-64, h-64, fill=0, stroke=1)
    c.setFillColor(HexColor('#153d35')); c.setFont('Helvetica-Bold', 28)
    c.drawString(56, h-87, 'GTSC')
    c.setFont('Helvetica', 8); c.drawString(56, h-108, 'GEM TESTING AND SALES CENTER')
    c.setFillColor(HexColor('#aa8c55')); c.setFont('Helvetica-Bold', 8)
    c.drawRightString(w-56, h-84, 'DEMONSTRATION ONLY')
    c.setStrokeColor(HexColor('#dfe2d7')); c.line(56, h-135, w-56, h-135)
    c.setFillColor(HexColor('#153d35')); c.setFont('Times-Roman', 33)
    c.drawString(56, h-193, 'A story in every facet.')
    c.setFont('Helvetica', 10); c.setFillColor(HexColor('#7a8179'))
    c.drawString(56, h-218, 'Sample gemstone report for reviewing the GTSC customer experience.')
    rows = [('Report number', record['number']),
            ('Report date', date.fromisoformat(record['issued_at']).strftime('%d.%m.%Y')),
            ('Species', record['species']), ('Variety', record['variety']),
            ('Weight', record['weight']), ('Colour', record['color']),
            ('Shape and cut', record['cut']), ('Dimensions', record['dimensions'])]
    y = h-278
    for label, value in rows:
        c.setFont('Helvetica', 8); c.setFillColor(HexColor('#7a8179')); c.drawString(56, y, label.upper())
        c.setFont('Helvetica', 12); c.setFillColor(HexColor('#153d35')); c.drawString(243, y-1, value)
        c.setStrokeColor(HexColor('#e2e3da')); c.line(56, y-18, w-56, y-18); y -= 43
    c.setFillColor(HexColor('#153d35')); c.setFont('Helvetica-Bold', 9)
    c.drawString(56, y-18, 'SAMPLE DATA - NOT AN ISSUED LABORATORY CERTIFICATE')
    c.setFont('Helvetica', 9); c.setFillColor(HexColor('#7a8179'))
    c.drawString(56, y-43, 'This document is only for testing public viewing, downloading, and saving reports.')
    c.drawString(56, y-60, 'It does not establish gemstone identity, ownership, treatment, origin, or value.')
    c.setFillColor(HexColor('#153d35')); c.setFont('Helvetica-Bold', 8)
    c.drawString(56, 61, 'GTSC DEMO'); c.drawRightString(w-56, 61, 'gtscshop.com  /  1 of 1')
    c.save()
    shutil.copy2(output, private / output.name)
    print(output)
