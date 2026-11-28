//@ pragma UseQApplication
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
//@ pragma Env QT_SCALE_FACTOR=1
//@ pragma Env QSG_RHI_BACKEND=vulkan
//@ pragma Env QSG_DISTANCEFIELD_ANTIALIASING=subpixel
//@ pragma IconTheme Papirus-Dark

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs
import qs.lock
import qs.services
import qs.surfaces.bar
import qs.surfaces.osd
import qs.surfaces.popup
import qs.surfaces.polkit
import qs.surfaces.dialog
import qs.surfaces.alttab
import qs.surfaces.capture
import qs.surfaces.desktop
import qs.surfaces.gamer
import qs.surfaces.launcher
import qs.surfaces.notifications
import qs.surfaces.screensharepicker
import qs.surfaces.wallpaperselector

ShellRoot {
    Component.onCompleted: {
        GlobalIpc;
        GlobalShortcuts;
        GlobalCache;
        GlobalStates;
        GlobalSettings;
        GlobalData;

        PowerProfilesService;
        PowerSaverService;
        NotificationService;
        InhibitorService;
        WeatherService;
        StocksService;
        CalendarService;
        NetworkService;
        MprisService;
        BrightnessService;
        OnScreenDisplayService;
        ClipboardService;
        ProcessesService;
        LauncherService;
        // ADAPTADO: o tradutor roda um LibreTranslate em venv, fora do escopo.
        // TranslateService;
        FilesService;
        HomeService;
        // ADAPTADO: o UpdateService é todo pacman/yay (ver P4 no docs/ESTADO.md).
        // Fica fora até a Fase 5 decidir se vira info do Nix ou some de vez.
        // UpdateService;
        TasksService;
        ColorPickerService;
        AltTabService;
        CommandsService;
        WallpaperService;
        WallhavenService;
        MonitorService;
        HyprlandService;
        LockService;
        ScreenShareService;

        if (GlobalData.wallpaperPath === "")
            Quickshell.execDetached([Paths.selectWallpaperScript, "--path", Paths.defaultWallpaper]);

        // ADAPTADO: a faxina do upstream matava um inotifywait apontado pro
        // banco do pacman, que aqui não existe. Sobrou o pw-dump, que é do
        // pipewire e pode mesmo ficar órfão.
        Quickshell.execDetached(["sh", "-c", `for p in '[n]otify-send --app-name=Updates' '[p]w-dump -m'; do pkill --older 120 -f "$p" 2>/dev/null; done`]);
    }

    Binding {
        target: GlobalIpc
        property: "launcher"
        value: launcher.item
    }
    Binding {
        target: GlobalIpc
        property: "dialog"
        value: dialog.item
    }
    Binding {
        target: GlobalIpc
        property: "popup"
        value: popup.item
    }
    Binding {
        target: GlobalIpc
        property: "capture"
        value: capture.item
    }
    Binding {
        target: GlobalIpc
        property: "screensharepicker"
        value: screensharepicker.item
    }

    LazyLoader {
        id: bar
        active: GlobalSettings.loadBar && !GamerMode.active
        component: Bar {}
    }

    LazyLoader {
        id: notifications
        active: GlobalSettings.loadNotifications && !GamerMode.active
        component: NotificationPopups {}
    }

    LazyLoader {
        id: osd
        active: GlobalSettings.loadOnScreenDisplay && !GamerMode.active
        component: OnScreenDisplay {}
    }

    LazyLoader {
        id: popup
        active: GlobalSettings.loadPopup && !GamerMode.active
        component: Popup {}
    }

    LazyLoader {
        id: launcher
        active: GlobalSettings.loadLauncher && !GamerMode.active
        component: Launcher {}
    }

    LazyLoader {
        id: monitorLabels
        active: GlobalSettings.loadLauncher && !GamerMode.active
        component: MonitorLabelsOverlay {}
    }

    LazyLoader {
        id: polkit
        active: GlobalSettings.loadPolkit
        component: Polkit {}
    }

    LazyLoader {
        id: dialog
        active: GlobalSettings.loadDialog && !GamerMode.active
        component: Dialog {}
    }

    LazyLoader {
        id: capture
        active: GlobalSettings.loadScreenCapture && !GamerMode.active
        component: ScreenCapture {}
    }

    LazyLoader {
        id: screensharepicker
        active: GlobalCache.loadScreenSharePicker
        component: ScreenSharePicker {}
    }

    LazyLoader {
        id: altTabSwitcher
        active: GlobalSettings.loadAltTabSwitcher && GlobalStates.showAltTabSwitcher
        component: AltTabSwitcher {}
    }

    LazyLoader {
        id: wallpaperSelector
        active: GlobalSettings.loadWallpaperSelector && GlobalStates.showWallpaperSelector
        component: WallpaperSelector {}
    }

    LazyLoader {
        id: lock
        active: GlobalCache.loadLockScreen
        component: LockContent {}
    }

    LazyLoader {
        id: desktop
        active: GlobalSettings.loadDesktop && !GamerMode.active
        component: Desktop {}
    }

    // O que sobra em modo gamer. Fica por último de propósito: é o único
    // Loader da casa cujo `active` é o modo ligado, não desligado.
    //
    // Não entram na regra, e por quê: a tela de bloqueio (travar a máquina em
    // modo gamer não pode deixar de bloquear), o seletor de compartilhamento
    // de tela e o polkit (são chamados por portal/daemon, e sumir calado
    // vira falha sem mensagem) e o alt-tab e o seletor de wallpaper (já são
    // carregados sob demanda, então custam zero parados).
    LazyLoader {
        id: gamer
        active: GamerMode.active
        component: GamerSurface {}
    }
}
