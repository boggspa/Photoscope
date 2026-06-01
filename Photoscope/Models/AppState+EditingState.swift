//
//  AppState+EditingState.swift
//  Photoscope
//

import AppKit
import CoreText
import Foundation
import OSLog
import SwiftUI

extension AppState {
    // MARK: - Active adjustments (base or selected layer)

    /// Read/write the adjustments for whichever layer is currently selected.
    var activeAdjustments: ColorAdjustments {
        get {
            if let id = selectedLayerID,
               let layer = correctionLayers.first(where: { $0.id == id }) {
                return layer.adjustments
            }
            return colorAdjustments
        }
        set {
            if let id = selectedLayerID,
               let idx = correctionLayers.firstIndex(where: { $0.id == id }) {
                correctionLayers[idx].adjustments = newValue
            } else {
                colorAdjustments = newValue
            }
        }
    }

    var selectedLayer: CorrectionLayer? {
        get { correctionLayers.first { $0.id == selectedLayerID } }
        set {
            guard let l = newValue,
                  let idx = correctionLayers.firstIndex(where: { $0.id == l.id })
            else { return }
            correctionLayers[idx] = l
        }
    }


}
