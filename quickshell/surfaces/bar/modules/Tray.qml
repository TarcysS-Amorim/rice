pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.SystemTray
import qs
import qs.components
import qs.surfaces.bar.modules.controlcenter

/**
 * Os apps em segundo plano. Na faixa é só a setinha; os ícones moram na
 * gaveta, que é o `SystrayPage` inteiro — a mesma peça que o painel antigo
 * usava, sem cópia.
 */
BarModule {
    id: root

    name: "tray"
    // Ícone de status: solto na faixa, sem fundo de grupo.
    showSegment: false
    baseWidth: Theme.sizes.barModuleBaseHeight
    expandedWidth: Theme.sizes.barTrayMenuWidth
    expandedHeight: Theme.sizes.barTrayMenuHeight

    menuIcon: "widgets"
    tooltip: SystemTray.items.values.length > 0 ? `Bandeja (${SystemTray.items.values.length})` : "Bandeja"

    initialContent: Item {
        MaterialSymbol {
            anchors.centerIn: parent
            // A seta aponta pra onde a gaveta vai: pra baixo fechada, pra
            // cima aberta.
            iconName: root.isExpanded ? "expand_less" : "expand_more"
            iconSize: 20
            color: SystemTray.items.values.length > 0 ? Theme.colors.textBright : Theme.colors.textMuted
            weight: 500
        }
    }

    expandedContent: SystrayPage {}
}
