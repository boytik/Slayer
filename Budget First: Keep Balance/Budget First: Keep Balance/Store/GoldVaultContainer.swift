//
//  GoldVaultContainer.swift
//  BudgetFirst
//
//  Core Data stack built entirely in code.
//  Models reference each other via UUID — no direct Core Data relationships.
//  Every entity uses financial-gamified naming.
//

import Combine
import CoreData
import SwiftUI

// MARK: - Gold Vault Container (Core Data Stack)

final class GoldVaultContainer: ObservableObject {
    
    static let shared = GoldVaultContainer()
    
    let persistentVault: NSPersistentContainer
    
    private init() {
        let model = GoldVaultContainer.forgeVaultSchema()
        persistentVault = NSPersistentContainer(name: "BudgetFirstVault", managedObjectModel: model)
        
        // 🔒 1.2 Security: Encrypt store when device is locked
        if let storeDesc = persistentVault.persistentStoreDescriptions.first {
            storeDesc.setOption(
                FileProtectionType.complete as NSObject,
                forKey: NSPersistentStoreFileProtectionKey
            )
        }
        
        persistentVault.loadPersistentStores { storeDescription, error in
            if let error = error as NSError? {
                ErrorReporter.shared.report(error, context: "loadPersistentStores", showToast: false)
                #if DEBUG
                fatalError("⚠️ Vault breach: \(error), \(error.userInfo)")
                #endif
            }
        }
        
        persistentVault.viewContext.automaticallyMergesChangesFromParent = true
        persistentVault.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
    }
    
    /// Quick access to the main context
    var mainLedger: NSManagedObjectContext {
        persistentVault.viewContext
    }
    
    /// Background context for heavy operations
    func backgroundLedger() -> NSManagedObjectContext {
        persistentVault.newBackgroundContext()
    }
    
    /// Save with safety check and error reporting
    func sealVault() {
        let context = mainLedger
        guard context.hasChanges else { return }
        do {
            try context.save()
        } catch {
            ErrorReporter.shared.report(error, context: "sealVault")
        }
    }
}

// MARK: - Schema Forge (Building NSManagedObjectModel in Code)

extension GoldVaultContainer {
    
    /// Builds the entire Core Data model programmatically
    static func forgeVaultSchema() -> NSManagedObjectModel {
        let model = NSManagedObjectModel()
        
        let epoch       = forgeEpochEntity()         // Period
        let guild       = forgeGuildEntity()          // Category
        let coinFlow    = forgeCoinFlowEntity()       // Transaction
        let tithe       = forgeTitheEntity()          // Mandatory Bill
        let dailyTally  = forgeDailyTallyEntity()     // Daily Aggregate
        let chronicle   = forgeChronicleEntity()      // Snapshot
        let guildRules  = forgeGuildRulesEntity()      // App Settings
        let commodity   = forgeCommodityEntity()       // Inflation Item
        let priceStamp  = forgePriceStampEntity()      // Price Entry
        
        model.entities = [
            epoch, guild, coinFlow, tithe,
            dailyTally, chronicle, guildRules,
            commodity, priceStamp
        ]
        
        return model
    }
    
    // ──────────────────────────────────────────────
    // MARK: 1) TreasureEpoch (Period / Salary Cycle)
    // ──────────────────────────────────────────────
    
    private static func forgeEpochEntity() -> NSEntityDescription {
        let entity = NSEntityDescription()
        entity.name = "TreasureEpoch"
        entity.managedObjectClassName = "TreasureEpoch"
        
        entity.properties = [
            attribute("epochID",            .UUIDAttributeType,      optional: false),
            attribute("originDate",         .dateAttributeType,      optional: false),  // start
            attribute("horizonDate",        .dateAttributeType,      optional: false),  // end
            attribute("incomeBounty",       .decimalAttributeType,   optional: false),  // income amount
            attribute("currencyRune",       .stringAttributeType,    optional: false),  // "USD","EUR"
            attribute("mintedAt",           .dateAttributeType,      optional: false),  // createdAt
            attribute("revisedAt",          .dateAttributeType,      optional: false),  // updatedAt
            attribute("calculusMode",       .stringAttributeType,    optional: false),  // "calendarMonth"/"custom"
            attribute("spendingPath",       .stringAttributeType,    optional: false),  // "card"/"cash"/"mixed"
            attribute("isReigning",         .booleanAttributeType,   optional: false),  // isActive
            attribute("scrollNote",         .stringAttributeType,    optional: true),   // optional note
        ]
        
        return entity
    }
    
    // ──────────────────────────────────────────────
    // MARK: 2) SpendingGuild (Category)
    // ──────────────────────────────────────────────
    
    private static func forgeGuildEntity() -> NSEntityDescription {
        let entity = NSEntityDescription()
        entity.name = "SpendingGuild"
        entity.managedObjectClassName = "SpendingGuild"
        
        entity.properties = [
            attribute("guildID",            .UUIDAttributeType,      optional: false),
            attribute("guildTitle",         .stringAttributeType,    optional: false),
            attribute("emblemIcon",         .stringAttributeType,    optional: false),  // SF Symbol name
            attribute("rankOrder",          .integer16AttributeType, optional: false),  // sort order
            attribute("isCloaked",          .booleanAttributeType,   optional: false),  // hidden
            attribute("isPinned",           .booleanAttributeType,   optional: false),
            attribute("isPatrolled",        .booleanAttributeType,   optional: false),  // risk watched
            attribute("expectedTribute",    .doubleAttributeType,    optional: false),  // expected share 0..1
            attribute("mintedAt",           .dateAttributeType,      optional: false),
            attribute("revisedAt",          .dateAttributeType,      optional: false),
            attribute("isAncient",          .booleanAttributeType,   optional: false),  // system (can't delete)
        ]
        
        return entity
    }
    
    // ──────────────────────────────────────────────
    // MARK: 3) CoinFlow (Transaction)
    // ──────────────────────────────────────────────
    
    private static func forgeCoinFlowEntity() -> NSEntityDescription {
        let entity = NSEntityDescription()
        entity.name = "CoinFlow"
        entity.managedObjectClassName = "CoinFlow"
        
        entity.properties = [
            attribute("flowID",             .UUIDAttributeType,      optional: false),
            attribute("epochID",            .UUIDAttributeType,      optional: false),  // ref → TreasureEpoch
            attribute("flowKind",           .stringAttributeType,    optional: false),  // "expense"/"income"/"tithe"
            attribute("treasure",           .decimalAttributeType,   optional: false),  // amount (always positive)
            attribute("ledgerDate",         .dateAttributeType,      optional: false),
            attribute("guildID",            .UUIDAttributeType,      optional: true),   // ref → SpendingGuild
            attribute("scrollMemo",         .stringAttributeType,    optional: true),   // note
            attribute("paymentChannel",     .stringAttributeType,    optional: true),   // "card"/"cash"/"transfer"
            attribute("originSource",       .stringAttributeType,    optional: false),  // "manual"/"titheAuto"
            attribute("mintedAt",           .dateAttributeType,      optional: false),
            attribute("revisedAt",          .dateAttributeType,      optional: false),
            attribute("isBanished",         .booleanAttributeType,   optional: false),  // soft delete
            attribute("banishedAt",         .dateAttributeType,      optional: true),
        ]
        
        return entity
    }
    
    // ──────────────────────────────────────────────
    // MARK: 4) RecurringTithe (Mandatory Bill)
    // ──────────────────────────────────────────────
    
    private static func forgeTitheEntity() -> NSEntityDescription {
        let entity = NSEntityDescription()
        entity.name = "RecurringTithe"
        entity.managedObjectClassName = "RecurringTithe"
        
        entity.properties = [
            attribute("titheID",            .UUIDAttributeType,      optional: false),
            attribute("epochID",            .UUIDAttributeType,      optional: false),  // ref → TreasureEpoch
            attribute("titheTitle",         .stringAttributeType,    optional: false),  // "Rent","Credit"
            attribute("tithedAmount",       .decimalAttributeType,   optional: false),
            attribute("dueDay",             .integer16AttributeType, optional: false),  // 1..31
            attribute("guildID",            .UUIDAttributeType,      optional: false),  // ref → SpendingGuild
            attribute("isEnforced",         .booleanAttributeType,   optional: false),  // active
            attribute("isHonored",          .booleanAttributeType,   optional: false),  // paid this period
            attribute("honoredFlowID",      .UUIDAttributeType,      optional: true),   // ref → CoinFlow
            attribute("mintedAt",           .dateAttributeType,      optional: false),
            attribute("revisedAt",          .dateAttributeType,      optional: false),
        ]
        
        return entity
    }
    
    // ──────────────────────────────────────────────
    // MARK: 5) DailyTally (Daily Aggregate / Cache)
    // ──────────────────────────────────────────────
    
    private static func forgeDailyTallyEntity() -> NSEntityDescription {
        let entity = NSEntityDescription()
        entity.name = "DailyTally"
        entity.managedObjectClassName = "DailyTally"
        
        entity.properties = [
            attribute("tallyID",            .UUIDAttributeType,      optional: false),
            attribute("epochID",            .UUIDAttributeType,      optional: false),  // ref → TreasureEpoch
            attribute("tallyDate",          .dateAttributeType,      optional: false),  // normalized 00:00
            attribute("totalDrain",         .decimalAttributeType,   optional: false),  // expenses
            attribute("totalInflow",        .decimalAttributeType,   optional: false),  // income
            attribute("tithePlanned",       .decimalAttributeType,   optional: false),  // mandatory for day
            attribute("biggestDrain",       .decimalAttributeType,   optional: false),  // largest expense
            attribute("biggestDrainGuild",  .UUIDAttributeType,      optional: true),   // ref → SpendingGuild
            attribute("revisedAt",          .dateAttributeType,      optional: false),
        ]
        
        return entity
    }
    
    // ──────────────────────────────────────────────
    // MARK: 6) VaultChronicle (Snapshot)
    // ──────────────────────────────────────────────
    
    private static func forgeChronicleEntity() -> NSEntityDescription {
        let entity = NSEntityDescription()
        entity.name = "VaultChronicle"
        entity.managedObjectClassName = "VaultChronicle"
        
        entity.properties = [
            attribute("chronicleID",        .UUIDAttributeType,      optional: false),
            attribute("epochID",            .UUIDAttributeType,      optional: false),  // ref → TreasureEpoch
            attribute("chronicleKind",      .stringAttributeType,    optional: false),  // "week7"/"epochEnd"
            attribute("mintedAt",           .dateAttributeType,      optional: false),
            attribute("payloadScroll",      .binaryDataAttributeType, optional: false), // JSON data
            attribute("summaryInscription", .stringAttributeType,    optional: false),  // short summary
        ]
        
        return entity
    }
    
    // ──────────────────────────────────────────────
    // MARK: 7) GuildRulebook (App Settings — singleton)
    // ──────────────────────────────────────────────
    
    private static func forgeGuildRulesEntity() -> NSEntityDescription {
        let entity = NSEntityDescription()
        entity.name = "GuildRulebook"
        entity.managedObjectClassName = "GuildRulebook"
        
        entity.properties = [
            attribute("rulebookID",         .UUIDAttributeType,      optional: false),
            attribute("hideTreasures",      .booleanAttributeType,   optional: false),  // hide amounts
            attribute("shieldInSwitcher",   .booleanAttributeType,   optional: false),
            attribute("heraldEnabled",      .booleanAttributeType,   optional: false),  // notifications
            attribute("calmMotionOverride", .booleanAttributeType,   optional: true),   // reduced motion
            attribute("playerEmoji",        .stringAttributeType,    optional: true),   // avatar emoji
            attribute("playerAlias",        .stringAttributeType,    optional: true),   // nickname
            attribute("mintedAt",           .dateAttributeType,      optional: false),
            attribute("revisedAt",          .dateAttributeType,      optional: false),
        ]
        
        return entity
    }
    
    // ──────────────────────────────────────────────
    // MARK: 8) MarketCommodity (Inflation Item)
    // ──────────────────────────────────────────────
    
    private static func forgeCommodityEntity() -> NSEntityDescription {
        let entity = NSEntityDescription()
        entity.name = "MarketCommodity"
        entity.managedObjectClassName = "MarketCommodity"
        
        entity.properties = [
            attribute("commodityID",        .UUIDAttributeType,      optional: false),
            attribute("commodityName",      .stringAttributeType,    optional: false),  // "Milk", "Bread"
            attribute("merchantName",       .stringAttributeType,    optional: false),  // store name
            attribute("measureUnit",        .stringAttributeType,    optional: true),   // "1L", "500g"
            attribute("emblemIcon",         .stringAttributeType,    optional: false),  // SF Symbol
            attribute("mintedAt",           .dateAttributeType,      optional: false),
            attribute("revisedAt",          .dateAttributeType,      optional: false),
        ]
        
        return entity
    }
    
    // ──────────────────────────────────────────────
    // MARK: 9) PriceStamp (Price Entry for Inflation)
    // ──────────────────────────────────────────────
    
    private static func forgePriceStampEntity() -> NSEntityDescription {
        let entity = NSEntityDescription()
        entity.name = "PriceStamp"
        entity.managedObjectClassName = "PriceStamp"
        
        entity.properties = [
            attribute("stampID",            .UUIDAttributeType,      optional: false),
            attribute("commodityID",        .UUIDAttributeType,      optional: false),  // ref → MarketCommodity
            attribute("stampPrice",         .decimalAttributeType,   optional: false),
            attribute("recordedAt",         .dateAttributeType,      optional: false),  // purchase date
            attribute("scrollMemo",         .stringAttributeType,    optional: true),   // optional note
            attribute("mintedAt",           .dateAttributeType,      optional: false),
        ]
        
        return entity
    }
}

// MARK: - Attribute Factory Helper

extension GoldVaultContainer {
    
    /// Creates an NSAttributeDescription with given parameters
    private static func attribute(
        _ name: String,
        _ type: NSAttributeType,
        optional: Bool,
        defaultValue: Any? = nil
    ) -> NSAttributeDescription {
        let attr = NSAttributeDescription()
        attr.name = name
        attr.attributeType = type
        attr.isOptional = optional
        if let defaultValue = defaultValue {
            attr.defaultValue = defaultValue
        }
        // Set default values for non-optional booleans
        if type == .booleanAttributeType && !optional && defaultValue == nil {
            attr.defaultValue = false
        }
        return attr
    }
}
