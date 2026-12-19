# 02 · DWG drawings: PDF copy with the document number

**Status:** MERGED in munaxa-docs [#206](https://github.com/munaxa/munaxa-docs/pull/206) (squash `1cb895b`), 19 Dec 2026. All CI checks passed. Not deployed.

## Owner decisions behind it

- **Route:** the owner picked "Free: draw on the PDF copy" (LibreDWG) on 19 Dec.
- **Reader package:** on 19 Dec the owner chose "Yes, test this package" for `@mlightcad/libredwg-web` 0.9.15, which is LibreDWG compiled to WebAssembly (GPL-3.0, no dependencies).
- **Title block (11:48 UTC):** the number belongs inside the drawing's own title block. The user designs the block, fills in their information and picks a field from the Docs list.

## What was built

- **`DwgRenderer`** handles `image/vnd.dwg`. It runs the reader in a separate child process (`dwg-reader.process.ts`) with a 768 MB heap, the per-format timeout (SIGKILL) and an output cap. A hostile file can only crash that process.
- **`domain/drawing.ts`** flattens the model space into paths and text. It covers:
  - lines and polylines with bulges, arcs, circles, ellipses and splines;
  - hatches and solids;
  - TEXT, MTEXT and attributes;
  - blocks with arrays, scale and rotation;
  - dimensions, drawn through their blocks;
  - hidden, frozen and no-plot layers, which are left out.
- **`drawing-pdf.ts`** draws one PDF page. A millimetre drawing up to A0 is drawn at true size, so a sheet made on the A3/A1 template prints as that sheet. Everything else is fitted to A1.
- **Fields in drawings:** text holding `{{DocNo}}`, `{{Revision}}`, `{{ApprovedDate}}`, `{{Number}}` or `{{Title}}` is recorded in the PDF catalog and filled at serve time. An approved revision shows the values; a draft shows the fields as typed. A drawing that has fields gets **no** footer band. A drawing without fields gets the standard footer band (Option A).
- **Templates:** the blank A3/A1 templates (`docs/templates/drawing`) now carry `Doc. No.: {{DocNo}}` and `Approved: {{ApprovedDate}}` in the footer strip.

## Test on the owner's real drawing

The owner sent a real DWG from another office: AutoCAD 2004 format, about 600 KB, 8 sheets in model space.

- **Read:** it read in under 1 second, with every sheet, title block and Arabic office name in place.
- **Field test:** `Doc. No.: {{DocNo}}` was typed into the title block. The approved copy showed `ENG-DWG-2026-0012-R1` there, with no extra band. See `dwg-title-block-field.png`.
- **Bug found and fixed:** a drawing saved **without units** was drawn as millimetres and came out A4 size with unreadable text. Unitless drawings are now fitted to A1; only `$INSUNITS` = mm is drawn at true size.
- **Seen, not fixed:** the drawing's Arabic labels use an old "keyboard-mapped" Arabic CAD font (for example `jwldL` = تصميم), so they print as Latin letters. A converter is possible because the letter mapping was worked out, but it is a new feature. The owner was asked and has not answered yet.

Pictures: `dwg-template-draft.png` and `dwg-template-approved.png` show the A3 template sample; `dwg-title-block-field.png` shows the owner's title block.

## Follow-up: templates and closed polylines (munaxa-docs [#207](https://github.com/munaxa/munaxa-docs/pull/207), MERGED `f8eb3c1`)

- **Templates:** the owner sent an example engineering title block. The A3/A1 templates now use a tall title block down the right-hand side: notes, revisions, status, company and logo, client, consultant, project / site, title, scale / date approved / drawn / checked, and project no. / drawing no. / revision. Docs fills Drawing no. `{{Number}}`, Revision `{{Revision}}`, Date approved `{{ApprovedDate}}`, Title `{{Title}}`, the top revision row and a bottom `Doc. No.: {{DocNo}}` line. See `dwg-template-right-title-block-approved.png`.
- **Owner confirmed (11:58 UTC):** in real use the customer keeps their own title block and types the fields where they want them; the template is only a starting point.
- **Bug fixed:** LibreDWG marks a closed LWPOLYLINE with flag 512, not bit 1, so borders and boxes were missing one side. Fixed, with a spec.

## Limits

- **Coverage:** model space only, everything drawn in black, no line types, line weights or raster images.
- **Licence:** GPL-3.0 means an on-premise installation must offer the package's source with the image.

## Still open

- **Office files:** view and print for Word, Excel and PowerPoint need LibreOffice in the image (`OFFICE_DRIVER=LIBREOFFICE`).
- **Arabic CAD fonts:** the converter waits for the owner's answer.
- **Testing:** stays off until the owner says start.
