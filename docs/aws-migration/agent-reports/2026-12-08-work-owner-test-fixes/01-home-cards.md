# Addendum 01: Work app home cards (owner item 4)

Date: 8 Dec 2026. Pull request: munaxa/munaxa-work#137.

## What the owner asked
The home cards (balance strip and action tiles) were uneven and not aligned.
Align them, give them equal sizes, put each kind in its own section, and show
the design before building. Tamer approved the design on 8 Dec ("The new design
is good"). He asked where the clock-in options went: they stay unchanged at the
top of the home screen.

## What was built
- Three titled sections under the clock-in card:
  - **My pay**: last pay across the full width, amount hidden until tapped.
  - **My leave days**: one card per current balance, two equal columns.
  - **Quick actions**: equal tiles, two per row: Ask for leave, My attendance,
    Payslips, Ask for a letter (when the company allows it), Approvals (managers).
- Cards in a row share one height with a shared minimum, so long names or large
  text grow the row instead of overflowing.
- New labels in English and Arabic: My pay, My leave days, Quick actions.

## Checks
- `flutter analyze`: no issues. `flutter test`: 99 passed.
- Home screenshots rendered in English, Arabic and 2x text.
- munaxa-work CI on #137 (see the PR).

## Not done
Not deployed. Needs a new APK at the next Testing start. Open from the main
report: the Annual "31 days" shown in the owner's photo still needs checking
against the 14/21 rule while Testing is up.
