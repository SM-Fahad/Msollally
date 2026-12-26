import Flutter
import StoreKit
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate {
  private var storeKitHandler: AnyObject?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if #available(iOS 10.0, *) {
      UNUserNotificationCenter.current().delegate = self
    }

    application.registerForRemoteNotifications()
    GeneratedPluginRegistrant.register(with: self)

    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(
        name: "msollaally/iap",
        binaryMessenger: controller.binaryMessenger
      )
      if #available(iOS 15.0, *) {
        let handler = StoreKit2ChannelHandler(channel: channel)
        storeKitHandler = handler
        channel.setMethodCallHandler { [weak handler] call, result in
          handler?.handle(call: call, result: result)
        }
      } else {
        channel.setMethodCallHandler { _, result in
          result(
            FlutterError(
              code: "unsupported_ios",
              message: "In-App Purchases require iOS 15.0 or later.",
              details: nil
            )
          )
        }
      }
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}

@available(iOS 15.0, *)
@MainActor
final class StoreKit2ChannelHandler {
  private let channel: FlutterMethodChannel
  private var unfinishedTransactions: [String: StoreKit.Transaction] = [:]
  private var updatesTask: Task<Void, Never>?

  init(channel: FlutterMethodChannel) {
    self.channel = channel
    startTransactionListener()
  }

  deinit {
    updatesTask?.cancel()
  }

  private func startTransactionListener() {
    updatesTask = Task { [weak self] in
      guard let self = self else { return }

      // Forward any unfinished transactions from previous sessions
      for await verification in StoreKit.Transaction.unfinished {
        await self.emitVerifiedUpdateIfValid(verification)
      }

      // Listen continuously for StoreKit 2 transaction updates (renewals, Ask-to-Buy, etc.)
      for await verification in StoreKit.Transaction.updates {
        await self.emitVerifiedUpdateIfValid(verification)
      }
    }
  }

  private func emitVerifiedUpdateIfValid(
    _ verification: VerificationResult<StoreKit.Transaction>
  ) async {
    guard case .verified(let transaction) = verification else { return }
    if transaction.revocationDate != nil { return }

    let txId = String(transaction.id)
    unfinishedTransactions[txId] = transaction
    let payload: [String: Any] = [
      "platform": "ios",
      "transactionId": txId,
      "signedTransactionInfo": verification.jwsRepresentation,
      "productId": transaction.productID,
      "isSandbox": Self.isSandboxTransaction(transaction),
    ]
    channel.invokeMethod("onTransactionUpdate", arguments: payload)
  }

  nonisolated func handle(call: FlutterMethodCall, result: @escaping FlutterResult) {
    Task { @MainActor in
      switch call.method {
      case "queryProducts":
        await self.queryProducts(call: call, result: result)
      case "purchase":
        await self.purchaseProduct(call: call, result: result)
      case "finishTransaction":
        await self.finishTransaction(call: call, result: result)
      case "restorePurchases":
        await self.restorePurchases(result: result)
      case "showManageSubscriptions":
        await self.showManageSubscriptions(result: result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func queryProducts(call: FlutterMethodCall, result: @escaping FlutterResult) async {
    guard let args = call.arguments as? [String: Any],
      let productIds = args["productIds"] as? [String]
    else {
      result([])
      return
    }

    let uniqueIds = Array(Set(productIds.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }))
    if uniqueIds.isEmpty {
      result([])
      return
    }

    do {
      let products = try await Product.products(for: uniqueIds)
      let serialized: [[String: Any]] = products.map { product in
        [
          "productId": product.id,
          "displayName": product.displayName,
          "description": product.description,
          "displayPrice": product.displayPrice,
          "price": NSDecimalNumber(decimal: product.price).doubleValue,
          "currencyCode": product.priceFormatStyle.currencyCode,
        ]
      }
      result(serialized)
    } catch {
      result(
        FlutterError(
          code: "query_failed",
          message: error.localizedDescription,
          details: nil
        )
      )
    }
  }

  private func purchaseProduct(call: FlutterMethodCall, result: @escaping FlutterResult) async {
    guard let args = call.arguments as? [String: Any],
      let productId = args["productId"] as? String,
      !productId.isEmpty
    else {
      result(
        FlutterError(
          code: "invalid_args",
          message: "productId is required for Apple IAP.",
          details: nil
        )
      )
      return
    }

    do {
      let products = try await Product.products(for: [productId])
      guard let product = products.first else {
        result(
          FlutterError(
            code: "product_not_found",
            message: "Subscription product is not available in the App Store yet.",
            details: productId
          )
        )
        return
      }

      var options: Set<Product.PurchaseOption> = []
      if let tokenStr = args["appAccountToken"] as? String,
        let uuid = UUID(uuidString: tokenStr)
      {
        options.insert(.appAccountToken(uuid))
      }

      let purchaseResult = try await product.purchase(options: options)
      switch purchaseResult {
      case .success(let verification):
        switch verification {
        case .verified(let transaction):
          let txId = String(transaction.id)
          // Hold unfinished until backend POST /subscriptions/iap/apple/verify succeeds!
          unfinishedTransactions[txId] = transaction
          result([
            "status": "purchased",
            "transactionId": txId,
            "signedTransactionInfo": verification.jwsRepresentation,
            "productId": transaction.productID,
            "isSandbox": Self.isSandboxTransaction(transaction),
          ])
        case .unverified(_, let verificationError):
          result(
            FlutterError(
              code: "unverified_transaction",
              message: verificationError.localizedDescription,
              details: nil
            )
          )
        }
      case .userCancelled:
        result(["status": "cancelled"])
      case .pending:
        result(["status": "pending"])
      @unknown default:
        result(["status": "unknown"])
      }
    } catch {
      result(
        FlutterError(
          code: "purchase_failed",
          message: error.localizedDescription,
          details: nil
        )
      )
    }
  }

  private func finishTransaction(call: FlutterMethodCall, result: @escaping FlutterResult) async {
    guard let args = call.arguments as? [String: Any],
      let txId = args["transactionId"] as? String,
      !txId.isEmpty
    else {
      result(false)
      return
    }

    if let cached = unfinishedTransactions.removeValue(forKey: txId) {
      await cached.finish()
      result(true)
      return
    }

    for await verification in StoreKit.Transaction.unfinished {
      if case .verified(let tx) = verification, String(tx.id) == txId {
        await tx.finish()
        result(true)
        return
      }
    }

    result(false)
  }

  private func restorePurchases(result: @escaping FlutterResult) async {
    do {
      try await AppStore.sync()
      var entitlements: [[String: Any]] = []

      for await verification in StoreKit.Transaction.currentEntitlements {
        guard case .verified(let transaction) = verification else { continue }
        if transaction.revocationDate != nil { continue }

        let txId = String(transaction.id)
        unfinishedTransactions[txId] = transaction
        entitlements.append([
          "transactionId": txId,
          "signedTransactionInfo": verification.jwsRepresentation,
          "productId": transaction.productID,
          "isSandbox": Self.isSandboxTransaction(transaction),
        ])
      }

      result(entitlements)
    } catch {
      result(
        FlutterError(
          code: "restore_failed",
          message: error.localizedDescription,
          details: nil
        )
      )
    }
  }

  private func showManageSubscriptions(result: @escaping FlutterResult) async {
    if let scene = UIApplication.shared.connectedScenes
      .compactMap({ $0 as? UIWindowScene })
      .first(where: { $0.activationState == .foregroundActive })
      ?? UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first
    {
      do {
        try await AppStore.showManageSubscriptions(in: scene)
        result(true)
        return
      } catch {
        // Fallback to App Store URL below
      }
    }

    if let url = URL(string: "https://apps.apple.com/account/subscriptions") {
      await UIApplication.shared.open(url)
      result(true)
    } else {
      result(false)
    }
  }

  private static func isSandboxTransaction(_ transaction: StoreKit.Transaction) -> Bool {
    if #available(iOS 16.0, *) {
      return transaction.environment != .production
    }
    return Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
  }
}
