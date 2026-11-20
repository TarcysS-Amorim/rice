# bnchroma — tira a paleta do wallpaper e preenche os templates.
# Upstream: https://github.com/bnsplits/bnchroma (commit fixo, como o resto do port).
#
# Rust puro: o `image` entra com default-features = false, então não há
# dependência de biblioteca C — nada de pkg-config nem buildInputs.
{
  lib,
  rustPlatform,
  fetchFromGitHub,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "bnchroma";
  version = "0.2.1";

  src = fetchFromGitHub {
    owner = "bnsplits";
    repo = "bnchroma";
    rev = "6e7fb7bb6b2b1686ac0fafbeb59c0861b0a1083a";
    hash = "sha256-H1xk5tSJI1CzSxOdufhBKYuyPGt2hDXsoYvZ3bMDo0s=";
  };

  cargoHash = "sha256-9qmwNI4gmuwbvXUj68Upf5FHK8yo9LjUEchdCtHs29c=";

  meta = {
    description = "Gera uma paleta de 16 cores a partir do wallpaper e renderiza templates";
    homepage = "https://github.com/bnsplits/bnchroma";
    license = lib.licenses.gpl3Only;
    mainProgram = "bnchroma";
    platforms = lib.platforms.linux;
  };
})
