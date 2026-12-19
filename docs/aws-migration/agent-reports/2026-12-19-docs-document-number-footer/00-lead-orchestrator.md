# Docs: document number in the footer of approved documents (proposal)

- **Date:** 19 Dec 2026
- **Asked by:** Tamer (owner), thread "Print document number on approved Docs"
- **Status:** proposal. **Owner decision 19 Dec 10:08 UTC: option A (number and revision, like his sample)** - he first tapped B on the card, then wrote "Go with option 1 not 2". He also asked that the same footer show in the Docs viewer and update by itself when a new revision is approved (it does: the footer is drawn at serve time from the revision being shown). Build follows in a munaxa-docs PR.
- **Repository checked:** munaxa-docs main `3fa4b54`.

## Owner ask

Documents uploaded into Docs should carry their document serial number in the footer once approved, so anyone holding a
paper copy can read the number and search for it in Docs. The revision number must be on it too (owner's sample:
`Doc. No.: ...-R2`, `Page (1 / 1)`). Show how it looks first.

## Mockups

A real-looking sample form ("New Employee Request", fictional company), English and Arabic. "Munaxa" stays in Latin letters on the Arabic pages.
Live canvas: https://claude.ai/artifact/S1HiuVW96PYfGdKYRAjNhG (owner's own view).

| Option | Footer | Picture |
| --- | --- | --- |
| A - number and revision | `Doc. No.: QMS-HR-F-2026-0042-R2` / `Controlled copy from Munaxa Docs` / `Page 1 / 1` | [option-a-en-ar.png](option-a-en-ar.png) |
| B - add approval date **[R]** | `Doc. No. QMS-HR-F-2026-0042 \| Revision 2 \| Approved 18/12/2026` / `Controlled copy from Munaxa Docs. Search this number to see the current revision.` / `Page 1 / 1` | [option-b-en-ar.png](option-b-en-ar.png) |
| C - B plus a QR code | Same as B with a QR code that opens the document in Docs (sign-in and permission still needed) | [option-c-en-ar.png](option-c-en-ar.png) |

Recommended on the card: **B** - paper alone answers "which revision, approved when" without a login, and it stays compact.

## What Docs already does [V]

- **Document numbers** (`prisma/schema.prisma` `Document.documentNumber`, ADR-0004, `docs/architecture/09-numbering-architecture.md`):
  reserved at submission, assigned at final approval inside the approval transaction, never changed, never reused (even
  after deletion). Format is configurable per tenant (segments such as `QMS-JO-AMM-QA-PROC-2026-0042`).
- **One number per document, not per revision.** A new revision keeps the number; revisions get a label beside it
  (`A, B, C` or `1.0, 1.1, 2.0`, `10-revision-architecture.md` §1).
- **Search already finds a document by its number** (search module reads `documentNumber`).
- **Downloads serve the original uploaded file unchanged.** No number is printed on downloads today.
- **Print and preview** go through a PDF "rendition" (`document-preview.service.ts`). When a confidentiality level has
  *watermark* on, `preview/infrastructure/watermark.ts` already stamps every page at serve time with a diagonal
  `CONTROLLED COPY` and a footer `number · viewer · time`. It uses a built-in Latin font only, so Arabic text cannot be
  drawn (Arabic viewer names fall back to the email).

## Which file types can get the footer [V]

| Type | Footer possible? |
| --- | --- |
| PDF | Yes, stamped on every page. |
| PNG, JPEG | Yes, they already get a one-page PDF rendition. |
| Word, Excel, PowerPoint (.docx/.doc/.xlsx/.xls/.pptx/.ppt) | Only after a LibreOffice converter is added. The released images carry none (`Dockerfile`: about 600 MB), so today these preview as text only and have nothing to stamp. |
| GIF, WebP, BMP, TIFF, DWG, TXT, CSV, ZIP | No (no PDF rendition). Download stays the original. |

## Proposed behaviour (to build after the owner picks)

1. The footer is drawn at serve time on the PDF copy, like the watermark today. The stored original is never changed,
   so its hash, check-ins and electronic signatures stay valid.
2. It appears on **Print** and on a new **"Download approved copy (PDF)"**. Plain download of the original stays as it is for
   people allowed to download.
3. Only documents with an assigned number (approved) get it. Drafts and pending reviews do not.
4. **New version:** same document number, new revision and new approval date in the footer, automatically, because it is drawn
   from the revision being printed. Old revisions printed from history show their own revision.
5. Text follows the user's language (English or Arabic, right-to-left). Arabic needs an embedded Arabic font with proper letter
   shaping; the current watermark code cannot do this, so it is part of the build.
6. If a document's own footer sits at the very bottom edge, the stamp goes in a thin band below it (page margin kept).
7. If option A's joined form (`...-0042-R2`) is picked, search must also accept the number with the `-R2` part.

## Open points for the owner

- Pick A, B or C (card in the thread).
- Whether Word/Excel/PowerPoint must be stamped too. That needs the converter added to the Docs server image (bigger image, new security scan).

## Notes

- Another thread is testing Docs approvals end to end at the same time; nothing here touched Docs code or Testing.
