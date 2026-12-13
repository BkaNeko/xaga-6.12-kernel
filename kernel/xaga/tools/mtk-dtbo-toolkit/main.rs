// SPDX-License-Identifier: GPL-3.0-or-later
//! Xaga single-overlay Android DT table + CERT2 fake-cert sign/verify.
//!
//! The container pack/extract/verify path (`dtbo_format`) is unsigned and
//! unchanged. The signing path (`dtbo_sign`) appends/injects an MTK SEC CERT2
//! fake certificate so a stock-signed DTBO slot accepts a rebuilt image
//! (legacy CVE-2023-20696 or modern CVE-2025-20730 bypass).
mod asn1_der;
mod cert_inject;
mod dtbo_format;
mod dtbo_sign;
mod part_header;

use dtbo_format::{assemble, default_meta, parse, read_header, reparse_check};
use std::{env, fs};

/// Verbose tracing to stderr, enabled by `-v`/`--verbose` or `VERBOSE=1`.
macro_rules! vprintln {
    ($($arg:tt)*) => {{
        if std::env::var_os("VERBOSE").map_or(false, |v| !v.is_empty() && v != "0") {
            eprintln!($($arg)*);
        }
    }};
}
pub(crate) use vprintln;

fn verify(image: &[u8], expected: Option<&[u8]>) -> Result<(), String> {
    let (size, header) = read_header(image)?;
    if header != 32 || image[12..24] != [0, 0, 0, 32, 0, 0, 0, 1, 0, 0, 0, 32] {
        return Err("expected a single Xaga DT table entry".into());
    }
    let table = parse(image)?;
    let entry = &table.entries[0];
    let blob = &table.blobs[0];
    if table.version != 0
        || !matches!(table.page_size, 2048 | 4096)
        || entry.dt_offset != 64
        || blob.len() < 40
        || blob[..4] != 0xd00dfeed_u32.to_be_bytes()
        || blob[4..8] != entry.dt_size.to_be_bytes()
    {
        return Err("invalid Xaga DTBO layout or FDT header".into());
    }
    reparse_check(image)?;
    if let Some(raw) = expected {
        if blob != raw || image != assemble(&default_meta(1, 2048), &table.blobs)? {
            return Err("DTBO differs from the expected Xaga overlay or metadata".into());
        }
    }
    println!(
        "DTBO structure OK: {size} bytes, page={}, id={}, rev={}, custom={:?}, FDT={} bytes",
        table.page_size,
        entry.id,
        entry.rev,
        entry.custom,
        blob.len()
    );
    Ok(())
}

const USAGE: &str = "usage:\n  \
  pack RAW IMAGE              pack a raw overlay .dtbo into an unsigned dt_table v0\n  \
  extract IMAGE RAW           extract the first DTB blob from an image\n  \
  verify IMAGE RAW            structural check of an unsigned image vs raw overlay\n  \
  sign IMAGE [OUT] [--template T] [--modern|--legacy] [-v]\n                              \
  inject a fake CERT2 (default legacy); T = stock signed image for the chain\n  \
  cert-verify IMAGE [-v]      verify an injected fake cert (auto-detect mode)";

struct SignArgs {
    image: String,
    out: Option<String>,
    template: Option<String>,
    modern: bool,
}

fn parse_sign_args(rest: &[std::ffi::OsString]) -> Result<SignArgs, String> {
    let mut positional: Vec<String> = Vec::new();
    let mut template = None;
    let mut modern = false;
    let mut it = rest.iter();
    while let Some(a) = it.next() {
        let s = a.to_string_lossy().into_owned();
        match s.as_str() {
            "--modern" => modern = true,
            "--legacy" => modern = false,
            "-v" | "--verbose" => env::set_var("VERBOSE", "1"),
            "--template" => {
                template = Some(
                    it.next()
                        .ok_or("--template needs a path")?
                        .to_string_lossy()
                        .into_owned(),
                );
            }
            other if other.starts_with("--template=") => {
                template = Some(other["--template=".len()..].to_string());
            }
            other if other.starts_with('-') => return Err(format!("unknown option {}", other)),
            other => positional.push(other.to_string()),
        }
    }
    if positional.is_empty() || positional.len() > 2 {
        return Err("sign needs IMAGE [OUT]".into());
    }
    Ok(SignArgs {
        image: positional[0].clone(),
        out: positional.get(1).cloned(),
        template,
        modern,
    })
}

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let args: Vec<_> = env::args_os().skip(1).collect();
    let op = args.first().map(|a| a.to_string_lossy().into_owned());
    match op.as_deref() {
        Some("pack") if args.len() == 3 => {
            let blobs = [fs::read(&args[1])?];
            let image = assemble(&default_meta(1, 2048), &blobs)?;
            verify(&image, Some(&blobs[0]))?;
            fs::write(&args[2], image)?;
        }
        Some("extract") if args.len() == 3 => {
            let image = fs::read(&args[1])?;
            verify(&image, None)?;
            fs::write(&args[2], &parse(&image)?.blobs[0])?;
        }
        Some("verify") if args.len() == 3 => {
            verify(&fs::read(&args[1])?, Some(&fs::read(&args[2])?))?;
        }
        Some("sign") if args.len() >= 2 => {
            let sa = parse_sign_args(&args[1..])?;
            let image = fs::read(&sa.image)?;
            let template = match &sa.template {
                Some(t) => Some(fs::read(t)?),
                None => None,
            };
            let mode = if sa.modern {
                cert_inject::BypassMode::Modern
            } else {
                cert_inject::BypassMode::Legacy
            };
            let signed = dtbo_sign::inject(&image, template.as_deref(), mode)?;
            let out = sa
                .out
                .unwrap_or_else(|| format!("{}.signed", sa.image));
            fs::write(&out, &signed)?;
            println!(
                "[OK] fake CERT2 injected ({}) -> {} ({} bytes)",
                if sa.modern { "Modern" } else { "Legacy" },
                out,
                signed.len()
            );
        }
        Some("cert-verify") if args.len() == 2 || args.len() == 3 => {
            if args.len() == 3 {
                env::set_var("VERBOSE", "1");
            }
            dtbo_sign::verify(&fs::read(&args[1])?, &args[1].to_string_lossy())?;
        }
        _ => return Err(USAGE.into()),
    }
    Ok(())
}
