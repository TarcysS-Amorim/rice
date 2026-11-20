# rice

Port para NixOS do desktop em Quickshell do [bnsplits/dotfiles](https://github.com/bnsplits/dotfiles)
(commit `5b401d3eb3b50014e53a20cae03a6541e5f135c9`).

Todo o crédito do desenho e do código original é do **bnsplits**. Este repo
adapta aquele trabalho ao NixOS; a licença continua a mesma, **GPL-3.0**
(ver `LICENSE`).

## Estrutura

```
nix/rice-sistema.nix   módulo NixOS: pacotes, fontes e serviços
nix/pkgs/              bnchroma.nix, bnclip.nix (Rust, compilados do fonte)
quickshell/            o shell portado
hypr/hyprland/lua/     módulos Lua do Hyprland
bnchroma/              config.toml + templates de cor
scripts/               scripts auxiliares ($BN_SCRIPTS)
assets/                fontes, tema GTK, wallpaper padrão
docs/PLANO.md          as fases do port
docs/ESTADO.md         o que está feito, decisões e pendências
docs/deps.md           cada pacote do upstream → atributo nixpkgs
```

## Instalar

Este port **não usa home-manager**. Os pacotes entram pelo módulo NixOS e os
arquivos de configuração vão pro `$HOME` por symlink.

```sh
# 1. acrescentar ao imports do /etc/nixos/configuration.nix:
#      /home/fall/rice/nix/rice-sistema.nix
sudo nixos-rebuild switch

# 2. ligar os diretórios no $HOME (idempotente; faz backup do que já existe)
~/rice/scripts/link-config
```

O estado do port está em `docs/ESTADO.md`.
