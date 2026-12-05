/// Tarifs réglementés de l'électricité (Tarif Bleu EDF, résidentiel, TTC), proposés comme valeurs de
/// départ dans les réglages de chauffage. Ils changent une à deux fois par an : la date du barème
/// est affichée avec eux, et l'utilisateur garde la main sur chaque champ.
library;

/// Une option du tarif réglementé pour un abonnement de 6 kVA.
class RegulatedTariff {
  const RegulatedTariff({
    required this.name,
    required this.pricePerKwh,
    required this.monthlyFee,
    this.offPeakPrice,
    this.offPeakFrom,
    this.offPeakTo,
  });

  final String name;

  /// Prix du kWh en euros (heures pleines pour l'option heures creuses).
  final double pricePerKwh;

  /// Prix du kWh en heures creuses, null pour l'option Base.
  final double? offPeakPrice;

  /// Plage courante des heures creuses (début compris, fin exclue, peut passer minuit), null pour
  /// l'option Base. Les heures exactes dépendent du compteur : c'est une valeur de départ.
  final int? offPeakFrom;
  final int? offPeakTo;

  /// Abonnement mensuel en euros.
  final double monthlyFee;
}

/// Barème du 1er août 2026 (source : barème TTC publié par EDF d'après la CRE).
const regulatedTariffDate = 'août 2026';
const regulatedTariffs = [
  RegulatedTariff(name: 'EDF Tarif Bleu Base 6 kVA', pricePerKwh: 0.2001, monthlyFee: 15.86),
  RegulatedTariff(
    name: 'EDF Tarif Bleu Heures creuses 6 kVA',
    pricePerKwh: 0.2142,
    offPeakPrice: 0.1589,
    offPeakFrom: 22,
    offPeakTo: 6,
    monthlyFee: 15.86,
  ),
];
