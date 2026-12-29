# Hardware & Building-Material Counter Biller

A counter till for hardware, sanitaryware, electrical and building-material
shops that sell by **piece, metre, kilogram and bundle** on the same ticket.
Part of **[Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/)** —
open-source tools for micro and small businesses in India and the Philippines.

Offline, on-device, no account, no network calls.

## What it does

- **Mixed-unit billing.** Each item carries its own selling unit (piece, metre,
  kg, bundle) and rate. A bill mixes units and adds up without forcing anything
  into "units".
- **Slab and bundle rates.** A rate can be a single price or a set of quantity
  slabs. Slabs are **all-units**: past a break, the *whole* quantity is billed
  at that slab's rate (how a hardware shop quotes it), and the bill shows which
  slab it used. A bundle is billed per bundle; a noted "pieces per bundle" is
  shown for reference only and never auto-converted.
- **Cuts and returns.** A cutting/labour charge can be added to a sale line; a
  return is its own line that subtracts. A bill can net to a refund.
- **An append-only register.** A finalised bill gets a number and is a receipt —
  never edited or deleted. A correction is a **new** bill that references and
  replaces the original; both are kept, and the day's and running totals are
  **derived by replaying** the register, so a late correction can never leave a
  total stale.
- **Weights & measures reverification.** Each scale, balance, weight, measure
  and tape with its next Legal Metrology reverification due date, overdue ones
  surfaced loudly. It shows the rule and the date; it never declares an
  instrument compliant.
- **Money in whole paise/centavos**, integers only — never a binary float. A
  line is rate × quantity, rounded half up to the minor unit.

## Who it's for

Hardware, sanitaryware, electrical and building-material shops in India and the
Philippines that sell by piece, length, weight and cut-to-size, and currently
bill on paper because a generic POS cannot hold mixed units at counter speed.

## Rules it implements

The tool surfaces the Legal Metrology **reverification intervals** and lets the
owner override them with the date on their own certificate. It does **not**
compute penalties or the standard-weights percentage needed to verify a
weighbridge — those are out of scope. Figures below were checked against the
sources on 22 December 2026; confirm them against the current rules before you
rely on them.

| Figure the tool uses | Value | Instrument | Source (checked) |
|---|---|---|---|
| Reverification interval | **24 months** | Weights, capacity & length measures, tape, beam scale, counter machine, petrol & diesel dispensers | Legal Metrology (General) Rules 2011, rule 27(2), as amended by G.S.R. 905(E), 18 Dec 2025 (Seventh Amendment) — [gazette PDF](https://www.simpliance.in/download/file/dXBsb2Fkcy9nb3Z0bm90aWZpY2F0aW9uL05vdGlmaWNhdGlvbiBvbiB0aGUgTGVnYWwgTWV0cm9sb2d5IChHZW5lcmFsKSBTZXZlbnRoIEFtZW5kbWVudCBSdWxlcywgMjAyNS5wZGY=), [summary](https://ssrana.in/articles/verification-of-weights-measures-legal-metrology-act/) |
| Reverification interval | **60 months** | Storage tanks | rule 27(2) (same amendment) |
| Reverification interval | **12 months** | Every other weight or measure | rule 27(2) (same amendment) |
| Electronic scales & weighbridges | **12 months (unverified reading)** | Not named in the 24-month list, so read as 12 months and marked "check current rules" in the app | derived from rule 27(2); not stated for these instruments |

The rule also requires reverification **after repair or reinstallation** — the
app resets the due date when you record a new verification date.

Intervals live in one place (`lib/domain/instruments.dart`) and each is marked
in the app as stated-by-the-rule or as an unverified reading. A due date can be
overridden per instrument with the certificate's own date.

## Install and run

Flutter 3.44+.

```sh
flutter pub get
flutter run                 # on a connected phone or emulator
flutter test                # pricing, slabs, register, reverification, round-trips
flutter analyze
flutter build apk --release # Android
```

## Scope and accuracy — what it does **not** do

- **No cloud, no sync, no backend, no network calls.** Data is on one device
  only; two devices cannot share it, and there is no automatic backup. The CSV
  export in Settings is the only backup and you must take it yourself. Only the
  person with the device (and its unlock) can read the local data file.
- **Not an accounting or GST package.** The receipt is this tool's own plain
  working layout, **not a prescribed statutory tax invoice**, and the app adds
  no tax. Check it against what your trade requires before using it as an
  invoice.
- **Does not weigh, measure or verify.** It bills what you weigh on your own
  instruments; the weights-and-measures tab is a reminder of reverification
  dates, not a certificate, and never declares an instrument compliant or legal.
- **Does not compute penalties** or the test-weight percentage for verifying a
  weighbridge. Statutory figures change; the ones it does show are overridable
  and marked where unverified.
- **Slabs are all-units, not marginal.** Past a break the whole quantity is
  billed at the slab rate. The bill shows the slab so there is no ambiguity.

## Siblings

Other retail and stock tools in Open MSME (same sector — use them, this tool
does not rebuild them) are listed on the
[Open MSME hub](https://sreenivas-sadhu-prabhakara.github.io/openmsme/),
including BoliKhata (voice credit ledger), ScanCat (barcode to price list),
the Tingi/Repack bulk-break pricer and the Jewellery HUID & making-charge biller.

## Licence

MIT. See [LICENSE](LICENSE).
