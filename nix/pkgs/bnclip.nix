# bnclip — histórico de área de transferência usado pela página "clipboard"
# do launcher. Upstream: https://github.com/bnsplits/bnclip (commit fixo).
#
# Rust puro, sem dependência de biblioteca C.
{
  lib,
  rustPlatform,
  fetchFromGitHub,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "bnclip";
  version = "0.2.1";

  src = fetchFromGitHub {
    owner = "bnsplits";
    repo = "bnclip";
    rev = "adef78ab2bfdf863150840474d5edb076d4bedc4";
    hash = "sha256-GbgtdBzRK73kPVGtozXNBYWeyyxGIJeCz9bWaCfgWgg=";
  };

  cargoHash = "sha256-JnCZSGxMDn8O8pwozVqu35WmBjRUJW0KWsTUm92TXJQ=";

  meta = {
    description = "Histórico de área de transferência em disco, com dedup por blake3";
    homepage = "https://github.com/bnsplits/bnclip";
    license = lib.licenses.gpl3Only;
    mainProgram = "bnclip";
    platforms = lib.platforms.linux;
  };
})
