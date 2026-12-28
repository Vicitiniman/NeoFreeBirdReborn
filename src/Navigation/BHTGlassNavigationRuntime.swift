import Foundation
import Darwin
import ObjectiveC
import SwiftShims
#if canImport(UIKit)
import UIKit
#endif

// These are the stdlib entry points used by Mirror's field reflection. The
// build SDK does not ship Swift's private SPI interface, but does ship the
// shared C metadata structure. Keep the declarations identical to the runtime.
@_silgen_name("swift_reflectionMirror_recursiveCount")
private func BHTGlassFieldCount(_ type: Any.Type) -> Int
@_silgen_name("swift_reflectionMirror_recursiveChildOffset")
private func BHTGlassFieldOffset(_ type: Any.Type, index: Int) -> Int
@_silgen_name("swift_reflectionMirror_recursiveChildMetadata")
private func BHTGlassFieldMetadata(_ type: Any.Type, index: Int,
                                  fieldMetadata: UnsafeMutablePointer<_FieldReflectionMetadata>) -> Any.Type

// A function stored in a concrete struct uses its concrete return convention.
// UnsafeMutablePointer<Function>.pointee instead reabstracts it to an indirect
// result. Copy this concrete slot's representation and balance its context.
private struct BHTGlassFactorySlot {
    var factory: () -> UIViewController
}

@_silgen_name("BHTInvokeGlassReplaceTabs")
private func BHTInvokeGlassReplaceTabs(
    _ array: UInt, _ identifier0: UInt, _ identifier1: UInt,
    _ object: UnsafeMutableRawPointer, _ function: UnsafeMutableRawPointer
)

fileprivate final class BHTGlassCache {
    weak var controller: AnyObject?
    weak var account: AnyObject?
    var originals: Any?
    var lastStorage: UInt = 0
    var generation: UInt = 0
    var accountToken = UUID().uuidString
    var applying = false
    var metadata: [[String: Any]] = []
    init(_ controller: AnyObject) { self.controller = controller }
}

// Preserve the host's concrete Tab values, factories and actions. Only owned
// destinations are cloned, with every assigned field checked by runtime type
// and bounds. Unknown layouts/exports leave X's native array untouched.
@objc(BHTGlassNavigationRuntime)
public final class BHTGlassNavigationRuntime: NSObject {
    static let replaceSymbol = "$s11XNavigation16TabBarControllerC11replaceTabs_9selectingySayAC0B0VG_AC0B10IdentifierVtF"
    private static var caches: [ObjectIdentifier: BHTGlassCache] = [:]
    private static var diagnostics: [String: Any] = ["state": "notObserved"]
    #if BHT_GLASS_TESTS
    static var testReplace: ((Any, String, AnyObject) -> Bool)?
    #endif

    @objc(needsUpdateForController:account:generation:)
    public static func needsUpdate(for controller: AnyObject, account: AnyObject?, generation: UInt) -> Bool {
        guard Thread.isMainThread, let cache = caches[ObjectIdentifier(controller)],
              cache.controller === controller else { return true }
        if cache.applying { return false }
        guard cache.account === account, cache.generation == generation,
              let ivar = class_getInstanceVariable(type(of: controller), "orderedTabs") else { return true }
        let offset = ivar_getOffset(ivar)
        guard offset >= MemoryLayout<UInt>.size,
              offset + MemoryLayout<UInt>.size <= class_getInstanceSize(type(of: controller)) else { return true }
        let storage = Unmanaged.passUnretained(controller).toOpaque().advanced(by: offset).load(as: UInt.self)
        return storage != cache.lastStorage
    }

    private static func field(_ value: Any, _ name: String) -> Any? {
        var mirror: Mirror? = Mirror(reflecting: value)
        while let current = mirror {
            if let child = current.children.first(where: { $0.label == name }) { return child.value }
            mirror = current.superclassMirror
        }
        return nil
    }

    // X 12.55 builds the Home compose action as TabBarAccessoryID.fab
    // with XIcon.plus. The same host class also displays unrelated controls.
    // Read Swift fields by name and leave the host and its action unmodified.
    @objc(isFloatingAccessory:)
    public static func isFloatingAccessory(_ host: AnyObject) -> Bool {
        guard let id = field(host, "id") else { return false }
        return field(id, "rawValue") as? String == "fab"
    }

    @objc(hasPostAction:)
    public static func hasPostAction(_ host: AnyObject) -> Bool {
        guard let content = field(host, "contentView"),
              let value = field(content, "action") else { return false }
        let mirror = Mirror(reflecting: value)
        let action: Any? = mirror.displayStyle == .optional ? mirror.children.first?.value : value
        guard let action, let icon = field(action, "icon"),
              Mirror(reflecting: icon).displayStyle == .enum else { return false }
        // Avoid localized labels and enum ordinals. In particular, composeDm,
        // composeLists and the dock expansion control have separate actions.
        switch String(describing: icon) {
        case "plus", "compose", "altCompose", "altComposePlus", "composeSquare": return true
        default: return false
        }
    }

    private static func rawID(_ tab: Any) -> String? {
        guard let identifier = field(tab, "identifier") else { return nil }
        return field(identifier, "rawValue") as? String
    }

    private static func storedFields(_ type: Any.Type) -> [String: (offset: Int, type: Any.Type)]? {
        let count = BHTGlassFieldCount(type)
        guard count > 0 && count <= 64 else { return nil }
        var fields: [String: (offset: Int, type: Any.Type)] = [:]
        for index in 0..<count {
            var metadata = _FieldReflectionMetadata()
            let childType = BHTGlassFieldMetadata(type, index: index, fieldMetadata: &metadata)
            defer { metadata.freeFunc?(metadata.name) }
            guard let name = metadata.name, unsafeBitCast(childType, to: UInt.self) != 0,
                  metadata.isStrong else { return nil }
            fields[String(cString: name)] = (BHTGlassFieldOffset(type, index: index), childType)
        }
        return fields.count == count ? fields : nil
    }

    static func canonicalPage(_ identifier: String, registry: [[String: Any]]) -> String? {
        if identifier.hasPrefix("nfb.settings.") { return "nfb_settings" }
        if identifier.hasPrefix("nfb.likes.") { return "likes" }
        let key = identifier.lowercased()
        let aliases = ["home": "home", "search": "guide", "explore": "guide", "guide": "guide",
                       "notifications": "ntab", "notification": "ntab", "ntab": "ntab",
                       "chat": "messages", "chats": "messages", "messages": "messages", "dms": "messages",
                       "grok": "grok", "communities": "communities", "bookmarks": "bookmarks",
                       "profile": "profile", "lists": "lists", "premium": "premium"]
        if let page = aliases[key] { return page }
        for entry in registry {
            guard let page = entry["page"] as? String, page != "likes", page != "nfb_settings" else { continue }
            if key == page.lowercased() { return page }
            if let number = entry["panelID"] as? NSNumber {
                let panel = number.stringValue
                if [panel, "panel_" + panel, "panel:" + panel, "panel-" + panel].contains(key) { return page }
            }
        }
        return nil
    }

    // The clone never assumes a fixed offset or writes to a live host value.
    static func clone<T>(_ template: T, id: String, title: String,
                         image: UIImage, selectedImage: UIImage,
                         factory: @escaping () -> UIViewController) -> T? {
        guard Mirror(reflecting: template).displayStyle == .struct,
        let fields = storedFields(T.self), fields.count == 8,
        let identifier = fields["identifier"], let icon = fields["icon"],
        let selectedIcon = fields["selectedIcon"], let label = fields["accessibilityLabel"],
        let root = fields["makeRootViewController"],
        icon.type == UIImage.self, selectedIcon.type == UIImage.self,
        label.type == String.self, root.type == (() -> UIViewController).self,
        // X 12.55 added a per-tab interceptor. Carrying an existing
        // interceptor into Settings or Likes can redirect a tap to its donor.
        let interceptor = field(template, "tapInterceptor"),
        Mirror(reflecting: interceptor).displayStyle == .optional,
        Mirror(reflecting: interceptor).children.isEmpty,
        let longPress = field(template, "longPressAction"),
        Mirror(reflecting: longPress).displayStyle == .optional,
        Mirror(reflecting: longPress).children.isEmpty,
        let retap = field(template, "reTapAction"),
        Mirror(reflecting: retap).displayStyle == .enum,
        Mirror(reflecting: retap).children.isEmpty else { return nil }
        guard let identifierValue = field(template, "identifier"),
              Mirror(reflecting: identifierValue).displayStyle == .struct,
              let identifierFields = storedFields(identifier.type), identifierFields.count == 1,
              let raw = identifierFields["rawValue"], raw.type == String.self else { return nil }
        let writes = [(identifier.offset + raw.offset, MemoryLayout<String>.size, MemoryLayout<String>.alignment),
                      (icon.offset, MemoryLayout<UIImage>.size, MemoryLayout<UIImage>.alignment),
                      (selectedIcon.offset, MemoryLayout<UIImage>.size, MemoryLayout<UIImage>.alignment),
                      (label.offset, MemoryLayout<String>.size, MemoryLayout<String>.alignment),
                      (root.offset, MemoryLayout<() -> UIViewController>.size, MemoryLayout<() -> UIViewController>.alignment)]
        guard writes.allSatisfy({ $0.0 >= 0 && $0.0 % $0.2 == 0 && $0.0 + $0.1 <= MemoryLayout<T>.size }) else { return nil }
        let ranges = writes.map { $0.0..<($0.0 + $0.1) }
        for i in ranges.indices {
            for j in ranges.indices where j > i {
                guard !ranges[i].overlaps(ranges[j]) else { return nil }
            }
        }
        guard let handle = dlopen(nil, RTLD_LAZY),
              let retainSymbol = dlsym(handle, "swift_retain"),
              let releaseSymbol = dlsym(handle, "swift_release") else { return nil }
        defer { dlclose(handle) }
        typealias RetainContext = @convention(c) (UnsafeRawPointer) -> UnsafeRawPointer
        typealias ReleaseContext = @convention(c) (UnsafeRawPointer) -> Void
        let retainContext = unsafeBitCast(retainSymbol, to: RetainContext.self)
        let releaseContext = unsafeBitCast(releaseSymbol, to: ReleaseContext.self)
        var result = template
        var factoryInstalled = false
        withUnsafeMutablePointer(to: &result) { pointer in
            let base = UnsafeMutableRawPointer(pointer)
            base.advanced(by: writes[0].0).assumingMemoryBound(to: String.self).pointee = id
            base.advanced(by: icon.offset).assumingMemoryBound(to: UIImage.self).pointee = image
            base.advanced(by: selectedIcon.offset).assumingMemoryBound(to: UIImage.self).pointee = selectedImage
            base.advanced(by: label.offset).assumingMemoryBound(to: String.self).pointee = title
            var slot = BHTGlassFactorySlot(factory: factory)
            guard MemoryLayout<BHTGlassFactorySlot>.size == 2 * MemoryLayout<UInt>.size,
                  BHTGlassFieldOffset(BHTGlassFactorySlot.self, index: 0) == 0 else { return }
            withUnsafePointer(to: &slot) { source in
                let bytes = UnsafeRawPointer(source)
                let function = bytes.load(as: UInt.self)
                let context = bytes.load(fromByteOffset: MemoryLayout<UInt>.size, as: UInt.self)
                let destination = base.advanced(by: root.offset)
                let oldContext = destination.load(fromByteOffset: MemoryLayout<UInt>.size, as: UInt.self)
                guard function != 0, context % UInt(MemoryLayout<UInt>.alignment) == 0,
                      oldContext % UInt(MemoryLayout<UInt>.alignment) == 0 else { return }
                if let address = UnsafeRawPointer(bitPattern: context) { _ = retainContext(address) }
                destination.storeBytes(of: function, as: UInt.self)
                destination.storeBytes(of: context, toByteOffset: MemoryLayout<UInt>.size, as: UInt.self)
                if let address = UnsafeRawPointer(bitPattern: oldContext) { releaseContext(address) }
                factoryInstalled = true
            }
            withExtendedLifetime(slot) {}
        }
        return factoryInstalled ? result : nil
    }

    @objc(applyToController:account:generation:visiblePages:registry:settingsFactory:likesFactory:)
    public static func apply(to controller: AnyObject, account: AnyObject?, generation: UInt,
                             visiblePages: [String], registry: [[String: Any]],
                             settingsFactory: @escaping () -> UIViewController,
                             likesFactory: @escaping () -> UIViewController) -> [[String: Any]] {
        guard Thread.isMainThread else { return [] }
        #if !BHT_GLASS_TESTS
        guard String(reflecting: type(of: controller)) == "XNavigation.TabBarController" else { return [] }
        #endif
        caches = caches.filter { $0.value.controller != nil }
        let key = ObjectIdentifier(controller)
        let cache = caches[key] ?? BHTGlassCache(controller)
        caches[key] = cache
        guard !cache.applying else { return cache.metadata }
        // Read only the array identity on repeated layout passes. Reflection,
        // cloning and native replacement run only when the input changes.
        if cache.account === account, cache.generation == generation,
           let ivar = class_getInstanceVariable(type(of: controller), "orderedTabs") {
            let offset = ivar_getOffset(ivar)
            if offset >= MemoryLayout<UInt>.size,
               offset + MemoryLayout<UInt>.size <= class_getInstanceSize(type(of: controller)) {
                let storage = Unmanaged.passUnretained(controller).toOpaque().advanced(by: offset).load(as: UInt.self)
                if storage == cache.lastStorage { return cache.metadata }
            }
        }
        guard let current = field(controller, "orderedTabs") else {
            diagnostics["state"] = "nativeArrayUnavailable"; return []
        }
        cache.applying = true
        defer { cache.applying = false }
        if cache.account !== account {
            cache.account = account; cache.originals = nil; cache.accountToken = UUID().uuidString
            cache.generation = 0; cache.lastStorage = 0
        }
        func open<T>(_ value: T) -> [[String: Any]] {
            applyArray(value, controller: controller, cache: cache, generation: generation,
                       visiblePages: visiblePages, registry: registry,
                       settingsFactory: settingsFactory, likesFactory: likesFactory)
        }
        return _openExistential(current, do: open)
    }

    private static func applyArray<T>(_ current: T, controller: AnyObject, cache: BHTGlassCache,
                                      generation: UInt, visiblePages: [String], registry: [[String: Any]],
                                      settingsFactory: @escaping () -> UIViewController,
                                      likesFactory: @escaping () -> UIViewController) -> [[String: Any]] {
        // Open the array's existential, retaining its actual Element type.
        guard let collection = current as? any BHTGlassArray else {
            diagnostics["state"] = "unsupportedNativeArray"; return []
        }
        return collection.applyGlass(controller: controller, cache: cache, generation: generation,
                                     visiblePages: visiblePages, registry: registry,
                                     settingsFactory: settingsFactory, likesFactory: likesFactory)
    }

    fileprivate static func rewrite<Element>(_ current: [Element], controller: AnyObject, cache: BHTGlassCache,
                                             generation: UInt, visiblePages: [String], registry: [[String: Any]],
                                             settingsFactory: @escaping () -> UIViewController,
                                             likesFactory: @escaping () -> UIViewController) -> [[String: Any]] {
        guard !current.isEmpty else { return [] }
        let currentStorage = withUnsafeBytes(of: current) { $0.load(as: UInt.self) }
        if cache.generation == generation && cache.lastStorage == currentStorage { return cache.metadata }
        let currentIDs = current.compactMap(rawID)
        guard currentIDs.count == current.count, Set(currentIDs).count == current.count else {
            cache.generation = generation
            cache.lastStorage = currentStorage
            diagnostics["state"] = "invalidNativeIdentifiers"
            return []
        }
        let incoming = zip(current, currentIDs).compactMap { tab, id in
            id.hasPrefix("nfb.") ? nil : tab
        }
        // Keep hidden native descriptors so toggles can restore them. Replace
        // cached values when X supplies fresh descriptors for the same ID.
        let ourLayout = currentStorage == cache.lastStorage || currentIDs.contains(where: { $0.hasPrefix("nfb.") })
        var originals = ourLayout
            ? cache.originals as? [Element] ?? [] : []
        for tab in incoming {
            if let index = originals.firstIndex(where: { rawID($0) == rawID(tab) }) { originals[index] = tab }
            else { originals.append(tab) }
        }
        guard !originals.isEmpty else { return [] }
        cache.originals = originals
        var metadata: [[String: Any]] = []
        var byPage: [String: Element] = [:]
        var unknown: [Element] = []
        for tab in originals {
            let identifier = rawID(tab)!
            guard let page = canonicalPage(identifier, registry: registry) else { unknown.append(tab); continue }
            byPage[page] = tab
            let imageNames = ["home": "house", "guide": "magnifyingglass", "ntab": "bell", "messages": "envelope",
                              "grok": "sparkles", "communities": "person.2", "profile": "person.crop.circle", "bookmarks": "bookmark"]
            var entry: [String: Any] = ["page": page, "title": field(tab, "accessibilityLabel") as? String ?? page,
                                        "image": "sf:" + (imageNames[page] ?? "square.grid.2x2")]
            if let panel = registry.first(where: { $0["page"] as? String == page })?["panelID"] { entry["panelID"] = panel }
            metadata.append(entry)
        }
        let homeRecognized = byPage["home"] != nil
        let wantsSettings = visiblePages.contains("nfb_settings")
        let wantsLikes = visiblePages.contains("likes")
        if wantsSettings, let icon = UIImage(systemName: "gearshape") {
            for template in originals {
                if let tab = clone(template, id: "nfb.settings." + cache.accountToken, title: "NeoFreeBird",
                                   image: icon, selectedImage: icon, factory: settingsFactory) {
                    byPage["nfb_settings"] = tab
                    break
                }
            }
        }
        if wantsLikes, let icon = UIImage(systemName: "heart"), let selected = UIImage(systemName: "heart.fill") {
            for template in originals {
                if let tab = clone(template, id: "nfb.likes." + cache.accountToken, title: "My Likes",
                                   image: icon, selectedImage: selected, factory: likesFactory) {
                    byPage["likes"] = tab
                    break
                }
            }
        }
        if (wantsSettings && byPage["nfb_settings"] == nil) || (wantsLikes && byPage["likes"] == nil) {
            // Retain all native destinations if every template carries a
            // host-owned action. Remember this input so layout stays idle.
            cache.generation = generation
            cache.lastStorage = currentStorage
            cache.metadata = metadata
            diagnostics = ["state": "noSafeTemplate", "settingsDestinationInstalled": false,
                           "likesDestinationInstalled": false]
            return metadata
        }
        var ordered: [Element] = []
        var placed = Set<String>()
        if homeRecognized {
            for page in ["home"] + visiblePages where placed.insert(page).inserted {
                if let tab = byPage[page] { ordered.append(tab) }
            }
            ordered.append(contentsOf: unknown)
        } else {
            ordered = originals
            for page in visiblePages where (page == "likes" || page == "nfb_settings") && placed.insert(page).inserted {
                if let tab = byPage[page] { ordered.append(tab) }
            }
        }
        let wantedIDs = ordered.compactMap(rawID)
        guard wantedIDs.count == ordered.count, Set(wantedIDs).count == wantedIDs.count else {
            diagnostics["state"] = "invalidReplacementIdentifiers"
            return []
        }
        let nativeSelected = field(controller, "selectedIdentifier").flatMap { field($0, "rawValue") as? String }
        let selected = nativeSelected.flatMap { wantedIDs.contains($0) ? $0 : nil } ?? wantedIDs[0]
        // Theme and sidebar changes also advance the preference generation.
        // Avoid replacing the whole bar when the order and selection still fit.
        var applied = currentIDs == wantedIDs && nativeSelected == selected
        let replacing = !applied
        if !applied { applied = replace(ordered, selecting: selected, on: controller) }
        guard applied else { diagnostics["state"] = "nativeReplaceUnavailable"; return cache.metadata }
        cache.generation = generation
        cache.lastStorage = replacing ? withUnsafeBytes(of: ordered) { $0.load(as: UInt.self) } : currentStorage
        cache.metadata = metadata
        diagnostics = ["state": "installed",
                       "nativePages": originals.compactMap { rawID($0).flatMap { canonicalPage($0, registry: registry) } },
                       "visiblePages": wantedIDs.compactMap { canonicalPage($0, registry: registry) },
                       "unrecognizedNativeCount": unknown.count, "settingsDestinationInstalled": wantsSettings,
                       "nativeHomeRecognized": homeRecognized, "customOrderApplied": homeRecognized,
                       "likesDestinationInstalled": wantsLikes, "concreteDescriptorType": String(reflecting: Element.self)]
        return metadata
    }

    private static func replace<T>(_ array: [T], selecting identifier: String, on object: AnyObject) -> Bool {
        #if BHT_GLASS_TESTS
        return testReplace?(array, identifier, object) ?? false
        #else
        guard MemoryLayout<[T]>.size == MemoryLayout<UInt>.size,
              MemoryLayout<String>.size == 2 * MemoryLayout<UInt>.size,
              let handle = dlopen(nil, RTLD_LAZY), let function = dlsym(handle, replaceSymbol) else { return false }
        defer { dlclose(handle) }
        let word = withUnsafeBytes(of: array) { $0.load(as: UInt.self) }
        withUnsafeBytes(of: identifier) { bytes in
            BHTInvokeGlassReplaceTabs(word, bytes.load(as: UInt.self), bytes.load(fromByteOffset: MemoryLayout<UInt>.size, as: UInt.self),
                                      Unmanaged.passUnretained(object).toOpaque(), function)
        }
        withExtendedLifetime((array, identifier, object)) {}
        return true
        #endif
    }

    @objc public static func diagnosticSnapshot() -> [String: Any] { diagnostics }
}

fileprivate protocol BHTGlassArray {
    func applyGlass(controller: AnyObject, cache: BHTGlassCache, generation: UInt,
                    visiblePages: [String], registry: [[String: Any]],
                    settingsFactory: @escaping () -> UIViewController,
                    likesFactory: @escaping () -> UIViewController) -> [[String: Any]]
}
extension Array: BHTGlassArray {
    fileprivate func applyGlass(controller: AnyObject, cache: BHTGlassCache, generation: UInt,
                                visiblePages: [String], registry: [[String: Any]],
                                settingsFactory: @escaping () -> UIViewController,
                                likesFactory: @escaping () -> UIViewController) -> [[String: Any]] {
        BHTGlassNavigationRuntime.rewrite(self, controller: controller, cache: cache, generation: generation,
                                           visiblePages: visiblePages, registry: registry,
                                           settingsFactory: settingsFactory, likesFactory: likesFactory)
    }
}
