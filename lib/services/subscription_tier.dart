class SubscriptionTier {
  const SubscriptionTier({
    required this.id,
    required this.name,
    required this.isFree,
  });

  final String id;
  final String name;
  final bool isFree;

  static const defaults = [
    SubscriptionTier(id: 'basic', name: 'عادي', isFree: false),
    SubscriptionTier(id: 'standard', name: 'متوسط', isFree: false),
    SubscriptionTier(id: 'strong', name: 'قوي', isFree: false),
  ];

  static List<SubscriptionTier> fromConfig(Map<String, dynamic>? data) => [
    for (final tier in defaults)
      SubscriptionTier(
        id: tier.id,
        name: (data?[tier.id] as Map?)?['name'] as String? ?? tier.name,
        isFree: (data?[tier.id] as Map?)?['mode'] == 'free',
      ),
  ];

  Map<String, String> toConfig() => {
    'name': name,
    'mode': isFree ? 'free' : 'subscription',
  };
}
