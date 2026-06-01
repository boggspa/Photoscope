//
//  MetadataEditorFields.swift
//  Photoscope
//

import CoreLocation
import SwiftUI

// MARK: - Camera Info Section

struct CameraInfoSection: View {
    let metadata: CameraInfo

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Camera Info")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 6) {
                if let make = metadata.make, !make.isEmpty {
                    HStack(spacing: 12) {
                        Text("Camera")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .frame(width: 70, alignment: .leading)
                        Text(make)
                            .font(.system(size: 10))
                            .lineLimit(1)
                    }
                }

                if let model = metadata.model, !model.isEmpty {
                    HStack(spacing: 12) {
                        Text("Model")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .frame(width: 70, alignment: .leading)
                        Text(model)
                            .font(.system(size: 10))
                            .lineLimit(1)
                    }
                }

                if let lens = metadata.lensModel, !lens.isEmpty {
                    HStack(spacing: 12) {
                        Text("Lens")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .frame(width: 70, alignment: .leading)
                        Text(lens)
                            .font(.system(size: 10))
                            .lineLimit(1)
                    }
                }

                if let focal = metadata.focalLength {
                    HStack(spacing: 12) {
                        Text("Focal Length")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .frame(width: 70, alignment: .leading)
                        Text(String(format: "%.1f mm", focal))
                            .font(.system(size: 10))
                    }
                }

                if let aperture = metadata.aperture {
                    HStack(spacing: 12) {
                        Text("Aperture")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .frame(width: 70, alignment: .leading)
                        Text(String(format: "ƒ/%.1f", aperture))
                            .font(.system(size: 10))
                    }
                }

                if let shutter = metadata.shutterSpeed {
                    HStack(spacing: 12) {
                        Text("Shutter Speed")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .frame(width: 70, alignment: .leading)
                        Text(shutter)
                            .font(.system(size: 10))
                    }
                }

                if let iso = metadata.iso {
                    HStack(spacing: 12) {
                        Text("ISO")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .frame(width: 70, alignment: .leading)
                        Text("\(iso)")
                            .font(.system(size: 10))
                    }
                }

                if let date = metadata.dateTimeOriginal {
                    HStack(spacing: 12) {
                        Text("Date Taken")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .frame(width: 70, alignment: .leading)
                        Text(date.formatted(date: .abbreviated, time: .standard))
                            .font(.system(size: 10))
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .proCard(cornerRadius: PhotoscopeTheme.cardCorner)
        }
    }
}

// MARK: - Keyword Tag View

struct KeywordTagView: View {
    @Binding var keywords: [String]
    @State private var newKeyword = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Existing tags (wrapping layout)
            if !keywords.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(keywords, id: \.self) { keyword in
                        HStack(spacing: 4) {
                            Text(keyword)
                                .font(.system(size: 10))
                                .lineLimit(1)
                            Spacer()
                            Button {
                                keywords.removeAll { $0 == keyword }
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 8, weight: .semibold))
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: PhotoscopeTheme.controlCorner, style: .continuous)
                                .fill(PhotoscopeTheme.accent.opacity(0.16))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: PhotoscopeTheme.controlCorner, style: .continuous)
                                .stroke(PhotoscopeTheme.accent.opacity(0.30), lineWidth: 0.7)
                        )
                    }
                }
            }

            // Add new keyword
            HStack(spacing: 6) {
                TextField("Add keyword...", text: $newKeyword)
                    .textFieldStyle(.plain)
                    .font(.system(size: 10))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .proCard(cornerRadius: PhotoscopeTheme.controlCorner)

                Button {
                    if !newKeyword.trimmingCharacters(in: .whitespaces).isEmpty {
                        keywords.append(newKeyword)
                        newKeyword = ""
                    }
                } label: {
                    Image(systemName: "plus")
                }
                .buttonStyle(.plain)
                .foregroundStyle(PhotoscopeTheme.accent)
                .disabled(newKeyword.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }
}

// MARK: - Location Editor

struct LocationEditorView: View {
    @Binding var location: GPSLocation
    @State private var geocodedAddress = ""
    @State private var isGeocoding = false
    @State private var geocodeError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Location")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    reverseGeocode()
                } label: {
                    Image(systemName: "location.magnifyingglass")
                        .font(.system(size: 10))
                }
                .buttonStyle(.plain)
                .foregroundStyle(PhotoscopeTheme.textSecondary)
                .padding(6)
                .proCard(cornerRadius: PhotoscopeTheme.controlCorner)
                .disabled(!hasValidCoordinates || isGeocoding)
                .help("Look up address from coordinates")
            }
            .padding(.horizontal, 4)

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text("Latitude")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .frame(width: 60, alignment: .leading)

                    TextField("", value: Binding(
                        get: { location.latitude ?? 0 },
                        set: { location.latitude = $0 }
                    ), format: .number)
                    .textFieldStyle(.plain)
                    .font(.system(size: 10))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .proCard(cornerRadius: PhotoscopeTheme.controlCorner)
                }

                HStack(spacing: 8) {
                    Text("Longitude")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .frame(width: 60, alignment: .leading)

                    TextField("", value: Binding(
                        get: { location.longitude ?? 0 },
                        set: { location.longitude = $0 }
                    ), format: .number)
                    .textFieldStyle(.plain)
                    .font(.system(size: 10))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .proCard(cornerRadius: PhotoscopeTheme.controlCorner)
                }

                HStack(spacing: 8) {
                    Text("Altitude")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .frame(width: 60, alignment: .leading)

                    TextField("", value: Binding(
                        get: { location.altitude ?? 0 },
                        set: { location.altitude = $0 }
                    ), format: .number)
                    .textFieldStyle(.plain)
                    .font(.system(size: 10))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .proCard(cornerRadius: PhotoscopeTheme.controlCorner)
                }

                // Geocoded address display
                if !geocodedAddress.isEmpty {
                    HStack(spacing: 0) {
                        Image(systemName: "mappin.circle.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(.blue)
                        Text(geocodedAddress)
                            .font(.system(size: 9))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                        Spacer()
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: PhotoscopeTheme.controlCorner, style: .continuous)
                            .fill(PhotoscopeTheme.accent.opacity(0.08))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: PhotoscopeTheme.controlCorner, style: .continuous)
                            .stroke(PhotoscopeTheme.accent.opacity(0.18), lineWidth: 0.7)
                    )
                }

                if let error = geocodeError {
                    HStack(spacing: 4) {
                        Image(systemName: "exclamationmark.circle")
                            .font(.system(size: 10))
                            .foregroundStyle(.red)
                        Text(error)
                            .font(.system(size: 9))
                            .foregroundStyle(.red)
                    }
                }
            }
            .padding(.horizontal, 4)
        }
    }

    private var hasValidCoordinates: Bool {
        (location.latitude ?? 0) != 0 && (location.longitude ?? 0) != 0
    }

    private func reverseGeocode() {
        guard let lat = location.latitude, let lng = location.longitude else { return }

        isGeocoding = true
        geocodeError = nil

        // Check cache first
        Task {
            if let cachedAddress = await ReverseGeocodingCache.shared.lookup(latitude: lat, longitude: lng) {
                DispatchQueue.main.async {
                    isGeocoding = false
                    geocodedAddress = cachedAddress
                    geocodeError = nil
                }
                return
            }

            // Cache miss: use CLGeocoder
            let geocoder = CLGeocoder()
            let clLocation = CLLocation(latitude: lat, longitude: lng)

            geocoder.reverseGeocodeLocation(clLocation) { placemarks, error in
                DispatchQueue.main.async {
                    isGeocoding = false

                    if error != nil {
                        geocodeError = "Failed to find address"
                        return
                    }

                    if let placemark = placemarks?.first {
                        let address = formatAddress(from: placemark)
                        geocodedAddress = address
                        geocodeError = nil

                        // Cache the result
                        Task {
                            await ReverseGeocodingCache.shared.store(latitude: lat, longitude: lng, address: address)
                        }
                    } else {
                        geocodeError = "No address found"
                    }
                }
            }
        }
    }

    private func formatAddress(from placemark: CLPlacemark) -> String {
        var parts: [String] = []

        if let name = placemark.name {
            parts.append(name)
        }
        if let city = placemark.locality {
            parts.append(city)
        }
        if let state = placemark.administrativeArea {
            parts.append(state)
        }
        if let country = placemark.country {
            parts.append(country)
        }

        return parts.joined(separator: ", ")
    }
}
