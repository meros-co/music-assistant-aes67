// SPDX-License-Identifier: AGPL-3.0-only
// Copyright (C) 2026 Meros Inc.

//! Compiles the parts of libaes67 the sender uses from the vendored submodule:
//! the packet arithmetic, SDP, SAP packets and stream identifiers. Sockets,
//! pacing and the SAP schedule are the sender's own.

fn main() {
    let root = std::path::Path::new("../vendor/aes67/aes67");
    let mut build = cc::Build::new();
    build.include(root.join("include")).std("c11");
    for file in ["rtp.c", "sdp.c", "sap.c", "ids.c"] {
        let path = root.join("src").join(file);
        println!("cargo:rerun-if-changed={}", path.display());
        build.file(path);
    }
    let os = std::env::var("CARGO_CFG_TARGET_OS").unwrap_or_default();
    if os == "linux" {
        // -std=c11 hides POSIX names such as O_CLOEXEC in glibc's headers (musl shows
        // them anyway); ids.c needs them. Not on the BSDs or macOS, where it would hide
        // arc4random_buf.
        build.define("_POSIX_C_SOURCE", "200809L");
    }
    if os == "windows" {
        build.define("_CRT_SECURE_NO_WARNINGS", None);
        // ids.c takes its key from the system random generator.
        println!("cargo:rustc-link-lib=bcrypt");
    }
    build.compile("aes67");
}
