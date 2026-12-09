//
//  DashboardViewModel.swift
//  community_app
//
//  Created by Heelin Mistry on 2026/04/30.
//

import Combine
import Foundation
import CommunityCore
import CoreLocation
import MapKit

@MainActor
public protocol DashboardViewModelProtocol: StateDrivenViewModel where DataType == DashboardModel {
    
    var lastKnownLocation: CLLocation? { get }
    var isAuthorized: Bool { get }
    var isSheetPresent: Bool { get }
    
    var dashboardModel: DashboardModel { get }
    
    func requestLocationAuthorization() async
    func getChats() async
    
    func matchFeed()
    func createMatchTapped()
    
    func nearbySuppliers()
    func nearbyProducts()
    
    func createSupplierTapped()
    func createProductTapped()
    
    func productTapped(productID: String)
    func supplierTapped(supplierID: String)
    func chatTapped(roomID: String)
    
    func cleanRouting()

}

@MainActor
public final class DashboardViewModel: DashboardViewModelProtocol {
    @Published public private(set) var state: ViewState<DashboardModel> = .idle
    
    @Published public private(set) var dashboardModel: DashboardModel = .init()
    
    @Published public private(set) var lastKnownLocation: CLLocation?
    @Published public private(set) var isAuthorized: Bool
    
    @Published public private(set) var isSheetPresent: Bool
    
    @Published var messages: [[String: Any]] = []
    @Published var isConnected = false
    
    private let router: NavigationRouter
    private let useCases: any DashboardUseCasesProvider
    private var fetchTask: Task<Void, Never>?
    private var webSocketTask: URLSessionWebSocketTask?
    
    private var cancellables = Set<AnyCancellable>()
    
    public init(
        useCases: any DashboardUseCasesProvider,
        router: NavigationRouter
    ) {
        self.useCases = useCases
        self.router = router
        self.isSheetPresent = (router.sheet == nil)
        self.isAuthorized = useCases.location.authorizationStatus == .authorizedAlways || useCases.location.authorizationStatus == .authorizedWhenInUse
        
        router.$sheet
            .map { $0 != nil }
            .assign(to: \.isSheetPresent, on: self)
            .store(in: &cancellables)
        
        setupObservers()
        matchFeed()
    }
    
    private func setupObservers() {
        useCases.location.authorizationStatusPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                print("Authorization received: \(String(describing: status))")
                guard let self = self else { return }
                self.isAuthorized = status == .authorizedAlways || status == .authorizedWhenInUse
            }
            .store(in: &cancellables)
        useCases.location.lastKnownLocationPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] location in
                print("Location received: \(String(describing: location))")
                self?.lastKnownLocation = location
            }
            .store(in: &cancellables)
        NotificationCenter.default.publisher(for: .matchCreated)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.matchFeed()
            }
            .store(in: &cancellables)
        NotificationCenter.default.publisher(for: .supplierCreated)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.nearbySuppliers()
            }
            .store(in: &cancellables)
        NotificationCenter.default.publisher(for: .productCreated)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.nearbyProducts()
            }
            .store(in: &cancellables)
    }
    
    public func matchFeed() {
        if state == .loading {
            return
        }
        
        fetchTask?.cancel()
        state = .loading
        fetchTask = Task {
            do {
                let response: Matches = try await useCases.matches.userRelatedMatches()
                if !Task.isCancelled {
                    dashboardModel.update(matches: response)
                    state = .success(dashboardModel)
                }
            } catch {
                if !Task.isCancelled {
                    self.state = .error(error.localizedDescription)
                }
            }
        }
    }
    
    public func requestLocationAuthorization() async {
        do {
            try await useCases.location.requestLocationAuthorization()
        } catch {
            state = .error(error.localizedDescription)
        }
    }
    
    public func getChats() async {
        if state == .loading {
            return
        }
        
        fetchTask?.cancel()
        state = .loading
        fetchTask = Task {
            do {
                let response: Chats = try await useCases.chats.userRelatedChats()
                if !Task.isCancelled {
                    dashboardModel.update(chats: response)
                    state = .success(dashboardModel)
                }
            } catch {
                if !Task.isCancelled {
                    self.state = .error(error.localizedDescription)
                }
            }
        }
    }
    
    public func nearbySuppliers() {
        if state == .loading {
            return
        }
        
        fetchTask?.cancel()
        state = .loading
        
        if let coordinate = lastKnownLocation?.coordinate {
            fetchTask = Task {
                do {
                    let request: LocationRequest = .init(
                        lat: coordinate.latitude,
                        lon: coordinate.longitude
                    )
                    let response: Suppliers = try await useCases.suppliers.userNearbySuppliers(request)
                    if !Task.isCancelled {
                        dashboardModel.update(suppliers: response)
                        state = .success(dashboardModel)
                    }
                } catch {
                    if !Task.isCancelled {
                        self.state = .error(error.localizedDescription)
                    }
                }
            }
        } else {
            state = .error("\n No location found")
        }
    }
    
    public func nearbyProducts() {
        if state == .loading {
            return
        }
        
        fetchTask?.cancel()
        state = .loading
        
        if let coordinate = lastKnownLocation?.coordinate {
            fetchTask = Task {
                do {
                    let request: LocationRequest = .init(
                        lat: coordinate.latitude,
                        lon: coordinate.longitude
                    )
                    let response: Products = try await useCases.products.userNearbyProducts(request)
                    if !Task.isCancelled {
                        dashboardModel.update(products: response)
                        state = .success(dashboardModel)
                    }
                } catch {
                    if !Task.isCancelled {
                        self.state = .error(error.localizedDescription)
                    }
                }
            }
        } else {
            state = .error("\n No location found")
        }
    }
    
    public func createMatchTapped() {
        router.sheet = .createMatch
    }
    
    public func createSupplierTapped() {
        router.sheet = .createSupplier
    }
    public func createProductTapped() {
        router.sheet = .advertiseProduct
    }
    
    public func productTapped(productID: String) {
        router.navigate(to: .productDetail(product_id: productID))
    }

    public func supplierTapped(supplierID: String) {
        router.navigate(to: .supplierDetail(supplier_id: supplierID))
    }

    public func chatTapped(roomID: String) {
        router.navigate(to: .chatDetail(room_id: roomID))
    }

    public func cleanRouting() {
        router.popToRoot()
    }
}
