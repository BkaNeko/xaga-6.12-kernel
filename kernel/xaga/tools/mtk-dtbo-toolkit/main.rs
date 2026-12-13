// SPDX-License-Identifier: GPL-3.0-or-later
//! Xaga single-overlay Android DT table. No certificate processing.
mod dtbo_format;
use dtbo_format::{assemble, default_meta, parse, read_header, reparse_check};
use std::{env, fs};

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

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let args: Vec<_> = env::args_os().skip(1).collect();
    match args.as_slice() {
        [op, raw, dest] if op == "pack" => {
            let blobs = [fs::read(raw)?];
            let image = assemble(&default_meta(1, 2048), &blobs)?;
            verify(&image, Some(&blobs[0]))?;
            fs::write(dest, image)?;
        }
        [op, src, dest] if op == "extract" => {
            let image = fs::read(src)?;
            verify(&image, None)?;
            fs::write(dest, &parse(&image)?.blobs[0])?;
        }
        [op, src, raw] if op == "verify" => {
            verify(&fs::read(src)?, Some(&fs::read(raw)?))?;
        }
        _ => return Err("usage: pack RAW IMAGE | verify IMAGE RAW | extract IMAGE RAW".into()),
    }
    Ok(())
}
