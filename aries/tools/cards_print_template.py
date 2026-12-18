"""
Makes imagient-cards/assets/print/cards.pdf, the artwork of the printed business cards, from the designer's
Illustrator files (saved with "Create PDF Compatible File"):

    python3 tools/cards_print_template.py Aries_CV_Final_Text_Vector.ai Aries_CV_Final_Text_Editabil.ai

Both files have 8 artboards of 90 x 55 mm with the designer's bleed around them (the PDF pages are the artboard and its
bleed, the TrimBox the artboard): the backs (Group, Shipping Agency, Interlink, Logistics), then the fronts in the
same order. cards.pdf keeps, in that order, with their boxes:
  pages 1-4  the backs, from the file with the text as outlines (no fonts needed);
  pages 5-8  the logo of each front, from the file with live text: its sample person (name, title, phone, emails,
             address and the squares before them) is taken out, so no one's details are kept. The plugin writes
             each person's own text, squares and QR code over it, in the browser (assets/print-pdf.js).
The Illustrator data (PieceInfo), the layers and the metadata are left out.
"""
import re
import sys

from pypdf import PdfReader, PdfWriter
from pypdf.generic import NameObject, StreamObject

vector, editable, out = sys.argv[1], sys.argv[2], (sys.argv[3] if len(sys.argv) > 3 else None)
out = out or __file__.replace('tools/cards_print_template.py', 'wordpress/imagient-cards/assets/print/cards.pdf')

w = PdfWriter()


def add(page, body):
    # a layer (/OC) is not carried over: plain marked content instead
    body = re.sub(rb'/OC\s*/MC\d+\s*BDC', b'/Layer BMC', body)
    for k in ('/PieceInfo', '/LastModified', '/Metadata'):
        page.pop(k, None)
    res = page['/Resources']
    res.pop('/Properties', None)
    s = StreamObject()
    s.set_data(body)
    page[NameObject('/Contents')] = w._add_object(s)
    w.add_page(page)


rv = PdfReader(vector)
for i in range(4):
    p = rv.pages[i]
    add(p, p.get_contents().get_data())

re_ = PdfReader(editable)
for i in range(4, 8):
    p = re_.pages[i]
    body = p.get_contents().get_data()
    # the sample person goes: the lines that show text, the fonts they set, and the squares before the lines
    # (everything else stays as it is, so the logo keeps its colours and clipping)
    body, n_text = re.subn(rb'(?m)^.*\bT[jJ]\s*$', b'', body)
    body = re.sub(rb'(?m)^\s*/T1_\d+ [-0-9.]+ Tf\s*$', b'', body)
    body, n_sq = re.subn(rb'[-0-9.]+ [-0-9.]+ -5\.155 6\.163 re\s+f\b', b'', body)
    assert n_text >= 6 and n_sq == 4, 'front %d: %d text lines, %d squares' % (i + 1, n_text, n_sq)
    assert not re.search(rb"\bT[jJ'\"]\s", body), 'front %d: text left' % (i + 1)
    p['/Resources'].pop('/Font', None)
    add(p, body)

for p in w.pages:
    p.compress_content_streams()
w.compress_identical_objects(remove_duplicates=True, remove_unreferenced=True)
w.add_metadata({'/Title': 'Aries business cards: artwork', '/Producer': 'Imagient Cards'})
with open(out, 'wb') as f:
    w.write(f)
print(out)
