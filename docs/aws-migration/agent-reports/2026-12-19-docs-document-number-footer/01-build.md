# Docs document number footer: build (19 Dec 2026)

Thread: "Print document number on approved Docs". Code: munaxa-docs PR #205 (branch `claude/project-thread-tcrfdq`).
MERGED 19 Dec 2026 as 9e1aacf. Not deployed. Testing stays off until the owner says start.

## What the owner asked, in order

1. Approved documents print their document number in the footer, so a paper copy can be found in Docs (mockups first).
2. Include the revision number, like his sample (`Doc. No.: ...-R2`, `Page (1 / 1)`).
3. Picked option A: number and revision, no approval date ("Go with option 1 not 2", 10:08 UTC).
4. The same footer in the Docs viewer, changing automatically when a new revision is approved.
5. The footer must be added to Word, Excel, PowerPoint and DWG, and a blank DWG template with room for the footer.
6. "Every editable document should have the footer."
7. Variables for the footer data, so a company can design its own block and put the values wherever it wants.
8. DWG card: picked "Free: draw on the PDF copy" (10:29 UTC).
9. Show sample documents (samples made and posted in the thread).
10. The fields must be listed in Docs, so users pick them instead of remembering them (10:44 UTC).
11. The footer is always in English (10:45 UTC).

## Built (docs#205)

| Part | What it does |
| --- | --- |
| PDF footer (`preview/infrastructure/document-footer.ts`) | Band of 34 pt added under every page of the PDF rendition at serve time: `Doc. No.: <number>-R2`, `Controlled copy from Munaxa Docs`, `Page i / n`. Always English, whatever the reader's language (owner, 10:45 UTC); the Arabic layout (IBM Plex Sans Arabic, fontkit shaping) stays in the code, unused. Honours rotated pages. Drawn after the watermark, never over the company's own footer. |
| Where it shows | Viewer, Print, and a new **Download approved copy** button. Only for a numbered document whose served revision is Published or Superseded. A new approval changes it by itself; history revisions print their own label. |
| In-file footer (`preview/domain/ooxml-footer.ts`) | The approved copy of a `.docx`, `.xlsx` or `.pptx` is the same file with the footer inside: Word locked footer block with live page fields (appended to the company footer, or a new footer), Excel printed footer on every sheet, PowerPoint text box on every slide. Restamping replaces the old stamp. |
| Variables | `{{DocNo}}`, `{{Number}}`, `{{Revision}}` (first issue `R0`), `{{ApprovedDate}}` (dd/MM/yyyy, tenant timezone), `{{Title}}`, typed anywhere (header, footer, title block, cell, slide). If any is present they are filled and no standard footer is added. Works when Word splits the text across runs. |
| Safety | Office files are read through the existing bounded ZIP reader (entry count, expansion ratio, size caps). A file that cannot be stamped is refused, never served without its number. A level that demands a watermark gets the stamped PDF instead of the editable file. Download approved copy needs `document:download` plus the level's allow-download, and is audited synchronously. |
| Fields list in Docs | A **Document number fields** button in the upload dialog and the document viewer opens the list: each field, what it becomes, an example, a Copy button, and a ready footer line to copy. English and Arabic screens. |
| Search | A number typed as printed (`...-0042-R2`, `... Rev. B`) finds the document. |
| Drawing template (`docs/templates/drawing/`) | A3 and A1 sheets: border, title block holding the variables, 12 mm clear strip at the bottom for the footer (hint on a non-plotting layer). DXF R2013, because no tool available here writes DWG safely; AutoCAD "Save As DWG" once. |

## Checks

- Unit specs run locally (scratch vitest, prettier 3.9.6): 29 of 29 pass (footer, token, printed number, watermark, in-file footer and variables, ZIP writer round trip).
- Real files made with python-docx/openpyxl/python-pptx, stamped by the code, reopened by those libraries and converted to PDF with LibreOffice: Word (new footer, appended to company footer, variables in a header table), Excel and PowerPoint, English and Arabic, all show the footer correctly.
- CI on the first commit (2ba9f1a): every check passed. CI on the later commits: see PR #205.

## Not done yet

- **Word/Excel/PowerPoint in the viewer and on Print** still need LibreOffice in the Docs image (`OFFICE_DRIVER=LIBREOFFICE`, about 600 MB). The editable approved copy works without it.
- **DWG** (owner picked the free PDF route): needs a DWG renderer (LibreDWG) that no Docs image has. LibreDWG cannot be downloaded or tested in this session (network blocks ftp.gnu.org and the Alpine mirror; the only reachable build, 0.9 from 2020, produced unusable output). Next step is a separate PR that builds it in CI.
