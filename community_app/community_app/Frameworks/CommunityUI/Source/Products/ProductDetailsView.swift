//
//  ProductDetailsView.swift
//  CommunityUI
//
//  Created by Heelin Mistry on 2026/07/26.
//

import SwiftUI
import Foundation
import CommunityCore
import MapKit
import CoreLocation
import PhotosUI 
import UIKit 

// MARK: - Main ProductDetailsView

public struct ProductDetailsView<T: ProductDetailsViewModelProtocol>: View {
    @EnvironmentObject private var router: NavigationRouter
    @StateObject private var viewModel: T
    
    // State to control the map's camera position
    @State private var mapCameraPosition: MapCameraPosition = .automatic
    
    // Temporary storage for camera image before passing to VM
    @State private var tempCameraImage: UIImage?
    
    // New state to control the presentation of the multi-tag picker sheet
    @State private var showMultiTagPicker: Bool = false
    
    public init(viewModel: @escaping @autoclosure () -> T) {
        _viewModel = StateObject(wrappedValue: viewModel())
    }
    
    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                switch viewModel.state {
                case .idle:
                    Text("Loading product details...")
                        .foregroundColor(Assets.theme.secondaryText)
                case .loading:
                    ProgressView("Loading Product Details...")
                        .controlSize(.large)
                case .success(let product):
                    VStack(alignment: .leading, spacing: 16) {
                        // MARK: - Image Carousel
                        if !viewModel.productImages.isEmpty {
                            TabView {
                                ForEach(viewModel.productImages, id: \.self) { imageUrl in
                                    AsyncImage(url: imageUrl) { image in
                                        image
                                            .resizable()
                                            .scaledToFill()
                                    } placeholder: {
                                        ProgressView()
                                    }
                                    .frame(maxWidth: .infinity, minHeight: 250, maxHeight: 300)
                                    .cornerRadius(12)
                                    .clipped()
                                }
                            }
                            .tabViewStyle(.page(indexDisplayMode: .always))
                            .indexViewStyle(.page(backgroundDisplayMode: .always))
                            .frame(height: 300)
                            .padding(.bottom, 8)
                        } else {
                            Image(systemName: "photo.fill")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 100, height: 100)
                                .foregroundColor(Assets.theme.secondaryText)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 50)
                        }
                        
                        // MARK: - Product Title
                        Text(product.title)
                            .font(.largeTitle)
                            .fontWeight(.bold)
                            .foregroundColor(Assets.theme.primaryAccent)
                        
                        // MARK: - Product Description
                        Text(product.description)
                            .font(.body)
                            .foregroundColor(Assets.theme.secondaryText)
                        
                        Divider()
                        
                        // MARK: - Tags Section
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Tags")
                                .font(.headline)
                                .foregroundColor(Assets.theme.secondaryText)
                            
                            if !product.tags.isEmpty {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack {
                                        ForEach(product.tags, id: \.self) { tag in
                                            TagChip(tag: tag)
                                        }
                                    }
                                }
                            } else {
                                Text("No tags available.")
                                    .font(.subheadline)
                                    .foregroundColor(Assets.theme.secondaryText.opacity(0.7))
                            }
                        }
                        
                        Divider()
                        
                        if product.is_creator {
                            // MARK: - Map Location and Service Radius
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Service Area")
                                    .font(.headline)
                                    .foregroundColor(Assets.theme.secondaryText)
                                
                                let productCoordinate = CLLocationCoordinate2D(latitude: product.latitude, longitude: product.longitude)
                                Map(position: $mapCameraPosition) {
                                    Marker(product.title, coordinate: productCoordinate)
                                    MapCircle(center: productCoordinate, radius: product.service_radius * 1000.0) // service_radius is in KM
                                        .stroke(Assets.theme.primaryAccent, lineWidth: 2)
                                        .foregroundStyle(Assets.theme.primaryAccent.opacity(0.1))
                                }
                                .frame(height: 200)
                                .cornerRadius(12)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color.gray.opacity(0.2), lineWidth: 1)
                                )
                                
                                // Distance from User
                                if let userLocation = viewModel.lastKnownLocation {
                                    Text("Distance from you: \(formattedDistance(from: userLocation, to: productCoordinate))")
                                        .font(.subheadline)
                                        .foregroundColor(Assets.theme.secondaryText)
                                } else if !viewModel.isAuthorized {
                                    Text("Location access denied. Enable in Settings for distance info.")
                                        .font(.subheadline)
                                        .foregroundColor(.red)
                                } else {
                                    Text("Getting your location...")
                                        .font(.subheadline)
                                        .foregroundColor(Assets.theme.secondaryText.opacity(0.7))
                                }
                                
                                // Get Directions button
                                Button {
                                    let placemark = MKPlacemark(coordinate: productCoordinate)
                                    let mapItem = MKMapItem(placemark: placemark)
                                    mapItem.name = product.title
                                    mapItem.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving])
                                } label: {
                                    Label("Get Directions", systemImage: "car.fill")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.large)
                                .tint(Assets.theme.primaryAccent)
                                .disabled(viewModel.lastKnownLocation == nil || !viewModel.isAuthorized)
                                .padding(.top, 8)
                            }
                            
                            Divider()
                        }
                        
                        // MARK: - Status Indicators
                        VStack(alignment: .leading, spacing: 8) {
                            if product.is_creator {
                                Label("Reviews", systemImage: "star.fill")
                                    .font(.body)
                                    .foregroundColor(Assets.theme.primaryAccent)
                                HStack {
                                    // Approved (Green Neon)
                                    HStack {
                                        SecondaryButton("Accepted (\(product.review_approved.count))") {}
                                    }
                                    .padding()
                                    .cornerRadius(15)
                                    .background(.green.opacity(0.3))

                                    // Pending (Yellow Neon)
                                    HStack {
                                        SecondaryButton("Pending (\(product.review_pending.count))") {}
                                    }
                                    .padding()
                                    .cornerRadius(15)
                                    .background(.yellow.opacity(0.3))

                                    // Rejected (Red Neon)
                                    HStack {
                                        SecondaryButton("Rejected (\(product.review_rejected.count))") {}
                                    }
                                    .padding()
                                    .cornerRadius(15)
                                    .background(.red.opacity(0.3))
                                }
                                .frame(maxWidth: .infinity)
                            }
                            
                            Label(product.is_available ? "Available" : "Not Available",
                                  systemImage: product.is_available ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .font(.body)
                            .foregroundColor(product.is_available ? .green : .red)
                        }
                        .padding(.vertical, 4)
                        
                        Divider()
                        
                        // MARK: - Action Buttons
                        VStack {
                            HStack {
                                if product.is_creator {
                                    Button {
                                        // Action to edit product (e.g., navigate to an edit screen)
                                        print("Edit Product Tapped")
                                    } label: {
                                        Label("Edit Product", systemImage: "pencil.circle.fill")
                                            .frame(maxWidth: .infinity)
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .controlSize(.large)
                                    .tint(Assets.theme.primaryAccent)
                                } else {
                                    Button {
                                        viewModel.chat()
                                    } label: {
                                        Label("Chat", systemImage: "message.circle.fill")
                                            .frame(maxWidth: .infinity)
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .controlSize(.large)
                                    .tint(Assets.theme.primaryAccent)
                                    
                                    Button {
                                        router.sheet = .reviewProduct(product.id)
                                    } label: {
                                        Label("Review", systemImage: "pencil.circle.fill")
                                            .frame(maxWidth: .infinity)
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .controlSize(.large)
                                    .tint(Assets.theme.primaryAccent)
                                }
                            }
                            .padding(.top, 8)
                        }
                        // Share product using its ID
                        ShareLink(item: URL(string: "community-app://com.mistcreation.community-app/product/\(product.id)")!) {
                            Label("Share", systemImage: "square.and.arrow.up")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                        .tint(Assets.theme.secondaryText)
                    }
                case .error(let message):
                    Text("Error: \(message)")
                        .foregroundColor(.red)
                        .font(.headline)
                        .padding()
                }
            }
            .padding() // Padding around the VStack content for all states
        }
        .navigationTitle("Product Details")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            Task {
                await viewModel.productDetail()
                await viewModel.requestLocationAuthorization()
            }
        }
        .sheet(isPresented: $viewModel.showImagePicker) {
            ImagePicker(selectedImages: $viewModel.selectedImages, allowsMultipleSelection: true)
                .onDisappear {
                    // ViewModel's selectedImages is directly updated by ImagePicker.
                    // Call handleImageSelection to process (e.g., validate, resize) them.
                    if !viewModel.selectedImages.isEmpty {
                        viewModel.handleImageSelection(images: viewModel.selectedImages)
                    }
                }
        }
        .sheet(isPresented: $viewModel.showCameraPicker) {
            CameraPicker(selectedImage: $tempCameraImage, sourceType: .camera)
                .onDisappear {
                    if let capturedImage = tempCameraImage {
                        viewModel.handleImageSelection(images: [capturedImage])
                        tempCameraImage = nil // Clear temporary image after processing
                    }
                }
        }
        .sheet(isPresented: $showMultiTagPicker) {
            MultiTagPickerView(
                availableTags: viewModel.detectedTags,
                chosenTags: $viewModel.chosenTags,
                theme: Assets.theme // Pass theme for consistent styling
            )
        }
    }
    
    // Helper function for distance, adapted from MatchDetailsView
    private func formattedDistance(from userLocation: CLLocation, to productCoordinate: CLLocationCoordinate2D) -> String {
        let productLocation = CLLocation(latitude: productCoordinate.latitude, longitude: productCoordinate.longitude)
        let distanceInMeters = userLocation.distance(from: productLocation)
        let distanceMeasurement = Measurement(value: distanceInMeters, unit: UnitLength.kilometers)
        
        let formatter = MeasurementFormatter()
        formatter.unitStyle = .long
        formatter.unitOptions = .providedUnit
        formatter.numberFormatter.maximumFractionDigits = 1
        
        return formatter.string(from: distanceMeasurement)
    }
}
