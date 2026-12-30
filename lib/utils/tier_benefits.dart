/// What a loyalty tier benefit is, so the app can act on it (LOY-07).
enum TierBenefit { offers, freeDelivery, payAfterDelivery, priority }

/// The server sends benefits as text, in the customer's language or as Admin
/// typed them (a French label can reach an English app), so the wording is
/// matched in all three languages. Null for a benefit only Admin's text explains.
TierBenefit? tierBenefitOf(String label) =>
    _labels[label.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ')];

const _labels = {
  'offers': TierBenefit.offers,
  'offres': TierBenefit.offers,
  'عروض': TierBenefit.offers,
  'free delivery': TierBenefit.freeDelivery,
  'livraison gratuite': TierBenefit.freeDelivery,
  'توصيل مجاني': TierBenefit.freeDelivery,
  'pay after delivery': TierBenefit.payAfterDelivery,
  'paiement après livraison': TierBenefit.payAfterDelivery,
  'الدفع بعد التوصيل': TierBenefit.payAfterDelivery,
  'priority': TierBenefit.priority,
  'priorité': TierBenefit.priority,
  'أولوية': TierBenefit.priority,
};
