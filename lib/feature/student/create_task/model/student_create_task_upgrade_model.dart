import 'package:get/get_rx/get_rx.dart';

class FeatureItem {
  final String title;
  final bool isAvailable;
  final String? subtitle;

  FeatureItem({
    required this.title,
    required this.isAvailable,
    this.subtitle,
  });
}

class PriceOption {
  final int id;
  final double amount;
  final String currency;
  final String billingInterval;
  final int durationInDays;
  final String formattedCharge;
  final String? appleProductId;
  final String? googleProductId;
  final String? googleBasePlanId;
  final RxnString storeDisplayPrice;

  PriceOption({
    required this.id,
    required this.amount,
    required this.currency,
    required this.billingInterval,
    required this.durationInDays,
    required this.formattedCharge,
    this.appleProductId,
    this.googleProductId,
    this.googleBasePlanId,
    String? initialStoreDisplayPrice,
  }) : storeDisplayPrice = RxnString(initialStoreDisplayPrice);

  String get displayCharge {
    final storePrice = storeDisplayPrice.value?.trim();
    if (storePrice != null && storePrice.isNotEmpty) {
      final intervalSuffix = billingInterval.isEmpty ? '' : '/$billingInterval';
      return '$storePrice$intervalSuffix';
    }
    return formattedCharge;
  }
}

class StudentCreateTaskUpgradeModel {
  final int? id;
  final String title;
  final String subTitle;
  final String discount;
  final bool isTrial;
  final List<String> features;
  final List<FeatureItem> detailedFeatures;
  final List<PriceOption> priceOptions;
  final RxBool isChecked;
  final Rxn<PriceOption> selectedPrice;

  StudentCreateTaskUpgradeModel({
    this.id,
    required this.title,
    required this.subTitle,
    this.discount = " ",
    this.isTrial = false,
    this.features = const [],
    this.detailedFeatures = const [],
    this.priceOptions = const [],
    PriceOption? initialSelectedPrice,
    bool initializedChecked = false,
  })  : isChecked = RxBool(initializedChecked),
        selectedPrice = Rxn<PriceOption>(initialSelectedPrice);

  int? get priceId => selectedPrice.value?.id;
  String get charge => selectedPrice.value?.displayCharge ?? '';

  factory StudentCreateTaskUpgradeModel.fromJson(
    Map<String, dynamic> json, {
    bool initializedChecked = false,
  }) {
    final List<PriceOption> priceOptions = _extractPriceOptions(json['prices']);
    final initialSelectedPrice = priceOptions.isNotEmpty ? priceOptions.first : null;

    final List<String> features = [];
    if (json['features'] is List) {
      features.addAll((json['features'] as List).map((e) => e.toString()));
    }

    final List<FeatureItem> detailedFeatures = [];
    final planFeatures = json['planFeatures'] as Map<String, dynamic>?;
    final config = json['configuration'] as Map<String, dynamic>?;

    if (planFeatures != null) {
      void addBool(String key, String title) {
        if (planFeatures.containsKey(key)) {
          detailedFeatures.add(FeatureItem(title: title, isAvailable: planFeatures[key] == true));
        }
      }
      
      addBool('createAndDownloadCV', 'Create & Download CV');
      addBool('cvPremiumTemplates', 'Premium CV Templates');
      if (planFeatures.containsKey('cvWatermarkEnabled')) {
        final hasWatermark = planFeatures['cvWatermarkEnabled'] == true;
        detailedFeatures.add(
          FeatureItem(
            title: 'Watermark-Free CV Export',
            isAvailable: !hasWatermark,
            subtitle: hasWatermark ? 'Includes LinkYetu watermark' : 'No watermark',
          ),
        );
      }
      addBool('createGigs', 'Create Gigs');
      addBool('createTasks', 'Task Creator');
      addBool('accessLibrary', 'Access Library');
      addBool('accessQuestionBank', 'Access Question Bank');
      addBool('applyForJobs', 'Apply for Jobs');
      addBool('applyForScholarships', 'Apply for Scholarships');
      addBool('accessFursaZone', 'Browse Fursa Zone');
      addBool('registerFursaZone', 'Register for Fursa Zone');
      addBool('convertFiles', 'Convert Files');
      addBool('aiChat', 'AI Chat');
      addBool('aiFindTodaysTasks', 'AI Find Today\'s Tasks');
      addBool('aiCreatePlans', 'AI Create Plans');
      addBool('aiExamQuizGeneration', 'AI Exam/Quiz Prep');
      addBool('aiStudyPlanCreation', 'AI Study Plan Creation');
      addBool('aiStudyPlanSessions', 'AI Study Plan Sessions');
      addBool('aiStudyPlanSessionChat', 'AI Study Plan Session Chat');
      addBool('referral', 'Referral Program');

      void addFeatureQuota(
        String limitKey,
        String periodKey,
        String title, {
        String? unlimitedKey,
      }) {
        if (!planFeatures.containsKey(limitKey)) return;
        final unlimited =
            unlimitedKey != null && planFeatures[unlimitedKey] == true;
        final limit = _toInt(planFeatures[limitKey]) ?? 0;
        final period = planFeatures[periodKey]?.toString().trim() ?? '';
        final isZeroUnlimited = unlimitedKey == null && limit == 0;
        final periodSuffix = period.isEmpty ? '' : ' / $period';
        detailedFeatures.add(
          FeatureItem(
            title: title,
            isAvailable: unlimited || isZeroUnlimited || limit > 0,
            subtitle: (unlimited || isZeroUnlimited)
                ? 'Unlimited'
                : (limit > 0 ? '$limit$periodSuffix' : null),
          ),
        );
      }

      addFeatureQuota(
        'aiQueryLimit',
        'aiQueryPeriod',
        'AI Query Limit',
        unlimitedKey: 'aiUnlimited',
      );
      addFeatureQuota(
        'fileConversionLimit',
        'conversionPeriod',
        'File Conversion Limit',
        unlimitedKey: 'fileConversionUnlimited',
      );
      addFeatureQuota('taskCreationLimit', 'taskCreationPeriod', 'Task Creation Quota');
      addFeatureQuota('createGigsLimit', 'createGigsPeriod', 'Gig Creation Quota');
      if (planFeatures.containsKey('aiExamQuizGenerationLimit')) {
        final limit = _toInt(planFeatures['aiExamQuizGenerationLimit']) ?? 0;
        final period = planFeatures['aiQueryPeriod']?.toString().trim() ?? '';
        detailedFeatures.add(
          FeatureItem(
            title: 'AI Exam/Quiz Prep Quota',
            isAvailable: limit >= 0 && (planFeatures['aiExamQuizGeneration'] != false),
            subtitle: limit == 0
                ? 'Unlimited'
                : '$limit${period.isEmpty ? '' : ' / $period'}',
          ),
        );
      }
    }

    if (config != null) {
      void addConfig(String limitKey, String periodKey, String title) {
        if (config.containsKey(limitKey)) {
          int limit = _toInt(config[limitKey]) ?? 0;
          String period = config[periodKey]?.toString() ?? '';
          detailedFeatures.add(FeatureItem(
            title: title,
            isAvailable: limit > 0,
            subtitle: limit > 0 ? '$limit per $period' : null,
          ));
        }
      }

      addConfig('bookAccessLimit', 'bookAccessPeriod', 'Book Access');
      addConfig('jobApplicationLimit', 'jobApplicationPeriod', 'Job Applications');
      addConfig('questionBankLimit', 'questionBankPeriod', 'Question Bank Access');
      addConfig('conversionLimit', 'conversionPeriod', 'Conversions');
      addConfig('cvGenerationLimit', 'cvGenerationPeriod', 'CV Generations');
    }

    return StudentCreateTaskUpgradeModel(
      id: _toInt(json['id']),
      title: json['name']?.toString() ?? 'Subscription',
      subTitle: json['description']?.toString() ?? '',
      isTrial: json['is_trial'] == true || json['isTrial'] == true,
      priceOptions: priceOptions,
      initialSelectedPrice: initialSelectedPrice,
      features: features,
      detailedFeatures: detailedFeatures,
      initializedChecked: initializedChecked,
    );
  }

  static List<PriceOption> _extractPriceOptions(dynamic prices) {
    if (prices is! List || prices.isEmpty) return [];

    final parsedPrices = prices
        .whereType<Map>()
        .where(
          (price) =>
              price['is_active'] == true ||
              price['isActive'] == true ||
              (!price.containsKey('is_active') &&
                  !price.containsKey('isActive')),
        )
        .map((price) {
          final id = _toInt(price['id']) ?? 0;
          final amount = _toDouble(price['amount']) ?? 0.0;
          final currency = price['currency']?.toString() ?? '';
          final billingInterval =
              price['billing_interval']?.toString() ??
              price['billingInterval']?.toString() ??
              '';
          final duration =
              _toInt(price['duration_in_days'] ?? price['durationInDays']) ?? 0;
          final appleId =
              (price['appleProductId'] ?? price['apple_product_id'])
                  ?.toString()
                  .trim();
          final googleId =
              (price['googleProductId'] ?? price['google_product_id'])
                  ?.toString()
                  .trim();
          final googleBasePlan =
              (price['googleBasePlanId'] ?? price['google_base_plan_id'])
                  ?.toString()
                  .trim();

          return PriceOption(
            id: id,
            amount: amount,
            currency: currency,
            billingInterval: billingInterval,
            durationInDays: duration,
            formattedCharge: _formatCharge(
              amount: amount,
              currency: currency,
              billingInterval: billingInterval,
            ),
            appleProductId: (appleId != null && appleId.isNotEmpty)
                ? appleId
                : null,
            googleProductId: (googleId != null && googleId.isNotEmpty)
                ? googleId
                : null,
            googleBasePlanId:
                (googleBasePlan != null && googleBasePlan.isNotEmpty)
                ? googleBasePlan
                : null,
          );
        })
        .toList(growable: false);

    return parsedPrices;
  }

  static String _formatCharge({
    required double? amount,
    required String currency,
    required String billingInterval,
  }) {
    if (amount == null) return '';

    final normalizedAmount = amount % 1 == 0
        ? amount.toStringAsFixed(0)
        : amount.toStringAsFixed(2);
    final normalizedCurrency = currency.isEmpty ? '' : '$currency ';
    final normalizedInterval = billingInterval.isEmpty
        ? ''
        : '/$billingInterval';

    return '$normalizedCurrency$normalizedAmount$normalizedInterval';
  }

  static double? _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '');
  }

  static int? _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }
}
