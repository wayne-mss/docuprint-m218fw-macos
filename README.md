# Fuji Xerox DocuPrint M218fw — macOS Driver

A CUPS driver that makes the **Fuji Xerox DocuPrint M218fw** work on modern macOS, where the official driver is no longer available (official Mac support stopped at OS X 10.8).

Tested on macOS 26 / Apple Silicon (arm64). Should also work on Intel Macs.

## Why this exists

The M218fw is a **GDI / host-based** printer: it has no PostScript or PCL interpreter inside. The host computer must render each page into a proprietary raster stream and send it to the printer. macOS's built-in "Generic PostScript / PCL" drivers therefore don't work.

The printer advertises `usb_CMD=HBPL` over Bonjour — it speaks **HBPL** (Host-Based Print Language). The open-source [`foo2zjs`](http://foo2zjs.rkkda.com/) project already implements HBPL2 for sibling models (DocuPrint M215/CM205). This project packages that encoder with a small PDF renderer and a CUPS filter into an installable macOS driver — no reverse engineering of the wire protocol needed.

## Features

- Print from any macOS app via the standard Print dialog (queue: `M218fw`)
- Text and graphics, A4 and other paper sizes
- Automatic fit-to-paper scaling (a Letter-size PDF printed on A4 is scaled to fit, not clipped)
- 600 × 600 dpi, 1-bit monochrome
- Network printing over raw port 9100 (`socket://`)
- One-click `.pkg` installer that registers the print queue automatically

## Quick start (build from source)

Requirements: macOS with Xcode Command Line Tools (`clang`, `swiftc`, `pkgbuild`). No Homebrew or third-party libraries needed.

```bash
git clone https://github.com/wayne-mss/docuprint-m218fw-macos.git
cd docuprint-m218fw-macos
chmod +x build.sh
./build.sh
```

This produces `DocuPrint_M218fw_Driver.pkg` in the repo root. Double-click it and enter your admin password. The installer:

1. Installs `foo2hbpl2`, `render_pdf`, and `m218hbpl` into `/Library/Printers/M218fw/`
2. Installs the PPD into `/Library/Printers/PPDs/Contents/Resources/`
3. Registers the `M218fw` print queue

Connect the printer to your network first. The installer auto-detects it by Bonjour name; if that fails, it will print instructions for adding the queue manually with the printer's IP:

```bash
sudo lpadmin -p M218fw -E -v socket://<PRINTER_IP>:9100 \
  -P /Library/Printers/PPDs/Contents/Resources/Fuji_Xerox-DocuPrint_M218fw.ppd
```

## How it works

```
PDF (from app)
   │
   ▼  CUPS filter: m218hbpl  (parses paper size from options)
   │
   ▼  render_pdf  (Swift + CoreGraphics → 600 dpi 1-bit PBM, scaled to paper)
   │
   ▼  foo2hbpl2   (PBM → HBPL2 stream, JBIG-compressed)
   │
   ▼  socket://printer:9100
```

| Component | Source | Purpose |
|---|---|---|
| `render.swift` | this project | Renders PDF pages to a raw P4 PBM at 600 dpi using CoreGraphics. Scales the page to the selected paper (the scale factor is points → pixels, i.e. `600/72 ≈ 8.334`). |
| `m218hbpl` | this project | CUPS filter. Reads the `media=` option, maps it to raster dimensions and an HBPL2 paper code, then chains the renderer and encoder. |
| `foo2hbpl2.c` + `jbig*.c/h` | [foo2zjs](http://foo2zjs.rkkda.com/) (GPLv2+, vendored in `vendor/`) | Encodes the bitmap into the HBPL2 stream with JBIG compression. |
| PPD | derived from foo2zjs's M215 PPD | Declares page sizes and the CUPS filter chain. |

**Important parameters** (learned the hard way):

- Use `-r600x600`. The 1200×600 mode produces vertical stripes on this machine.
- **Never add `-P`** — on this monochrome printer it causes vertical stripes.
- A4 → `-p1`, Letter → `-p4`.

## Limitations

- Print only: scanning and faxing are handled by separate protocols and are out of scope.
- Fixed at 600 × 600 dpi (the printer's advertised 1200 dpi mode is unreliable here).
- Built and tested on Apple Silicon; building on Intel Mac should work but is unverified.
- The installer's printer auto-detection relies on common Bonjour names; manual IP setup is always available.

## License

This project is licensed under the **GNU General Public License v2.0 (or later)** — see [LICENSE](LICENSE).

The vendored `foo2hbpl2` encoder and JBIG library are also GPLv2+ (see `vendor/FOO2ZJS-COPYING` and the headers in `vendor/`). Original authors: Rick Richardson (foo2zjs), Markus Kuhn (jbig-kit).

## Credits

- [foo2zjs](http://foo2zjs.rkkda.com/) by Rick Richardson — the HBPL encoder that made this possible.
- Everyone in the Linux/CUPS community who documented HBPL and the DocuPrint M-series.
