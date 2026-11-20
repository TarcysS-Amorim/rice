-- ========================================
--         ENVIRONMENT VARIABLES
-- ========================================
-- Portado do upstream. Fora daqui saíram os caminhos do Arch
-- (/usr/lib/qt6/bin, /usr/bin/vendor_perl, /opt/android-sdk) e as entradas de
-- PATH do ambiente de desenvolvimento do autor (spicetify, pnpm, flutter,
-- pub-cache, herd-lite), que não existem nesta máquina.
--
-- O nix/rice-sistema.nix já define BN_SCRIPTS, QT_QPA_PLATFORMTHEME, XCURSOR_THEME
-- e XCURSOR_SIZE em environment.sessionVariables. Repetir aqui não é redundância
-- boba: hl.env vale pros processos que o próprio Hyprland sobe, inclusive quando
-- a sessão não passou pelo login shell.

local HOME = os.getenv("HOME")
local PATH = os.getenv("PATH")

local BN_SCRIPTS = HOME .. "/rice/scripts"

hl.env("PATH", BN_SCRIPTS .. ":" .. HOME .. "/.local/bin:" .. PATH)
hl.env("BN_SCRIPTS", BN_SCRIPTS)

-- Decisão D10: qt6ct no lugar do "kde" do upstream.
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("QT_AUTO_SCREEN_SCALE_FACTOR", "1")

hl.env("GDK_SCALE", "1")
hl.env("GDK_BACKEND", "wayland,x11,*")

hl.env("XCURSOR_THEME", "Bibata-Modern-Ice")
hl.env("XCURSOR_SIZE", "24")

hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto") -- no upstream está "ELECTRO_", erro de digitação
hl.env("_CHROMIUM_USE_WAYLAND", "1")
hl.env("BROWSER", "brave")

-- O XDG_MENU_PREFIX = "arch-" do upstream saiu: é correção de um caminho
-- específico do Arch pro menu "abrir com" do Dolphin.

-- O tema vive em assets/themes/bn-adw e o bnchroma reescreve as cores dele a
-- cada troca de wallpaper. A linha repetida é do upstream: a segunda chamada
-- com `true` também exporta pro ambiente dos processos filhos.
hl.env("GTK_THEME", "bn-adw")
hl.env("GTK_THEME", "bn-adw", true)

-- Segredos (chaves de Wallhaven/Unsplash, token do Todoist) ficam num arquivo
-- fora do git. Criado vazio na primeira execução pra que o require nunca falhe.
local secrets_path = HOME .. "/rice/hypr/hyprland/lua/secrets.lua"
local f = io.open(secrets_path, "r")
if f then
    f:close()
else
    f = io.open(secrets_path, "w")
    if f then
        f:write("-- Segredos locais. Fora do git (ver .gitignore).\n")
        f:write("-- Ex.: hl.env(\"WALLHAVEN_API_KEY\", \"...\")\n")
        f:close()
    end
end

pcall(function() require("hyprland.lua.secrets") end)
