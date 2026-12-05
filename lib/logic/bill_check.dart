/// Facture réelle contre estimation de Home : l'écart dit si la puissance ou le prix du kWh saisis
/// sont justes. Une facture couvre tout l'appartement : l'estimation, elle, ne compte que les
/// clims réglées, donc l'écart est un repère et non une preuve.
library;

import 'heating_costs.dart';

String monthKey(int pYear, int pMonth) =>
    '${pYear.toString().padLeft(4, '0')}-'
    '${pMonth.toString().padLeft(2, '0')}';

/// Coût estimé du mois [pMonth] de l'année [pYear] pour les clims [pHosts], d'après leurs heures de
/// marche gardées ; null s'il manque une puissance ou le prix du kWh, ou si aucun jour du mois n'est
/// gardé.
double? acMonthCost(AcRuns pRuns, Iterable<String> pHosts, int pYear, int pMonth) {
  final vPrice = pRuns.pricePerKwh;
  if (vPrice == null) {
    return null;
  }
  final vPrefix = monthKey(pYear, pMonth);
  var vTotal = 0.0;
  var vSeen = false;
  for (final vHost in pHosts) {
    final vKw = pRuns.kwByHost[vHost];
    if (vKw == null) {
      return null;
    }
    final vLog = pRuns.logOf(vHost);
    var vMinutes = 0;
    var vCheapMinutes = 0;
    for (final vEntry in vLog.minutesByDay.entries) {
      if (vEntry.key.startsWith(vPrefix)) {
        vSeen = true;
        vMinutes += vEntry.value;
        vCheapMinutes += vLog.offPeakByDay[vEntry.key] ?? 0;
      }
    }
    final vCheapPrice = pRuns.offPeakPrice ?? vPrice;
    vTotal += vKw * ((vMinutes - vCheapMinutes) * vPrice + vCheapMinutes * vCheapPrice) / 60;
  }

  return vSeen ? vTotal : null;
}

/// Part d'une facture qui est de la consommation : la facture moins l'abonnement, que les heures de
/// marche n'expliquent pas. Null sans facture ou quand l'abonnement la dépasse.
double? billEnergy(double? pBill, double? pFee) {
  if (pBill == null) {
    return null;
  }
  final vEnergy = pBill - (pFee ?? 0);

  return vEnergy > 0 ? vEnergy : null;
}

/// Estimation et facture d'un mois.
class BillCheck {
  const BillCheck({required this.estimated, required this.real});

  final double estimated;
  final double real;

  /// Facture moins estimation : positif quand la facture est plus haute.
  double get gap => real - estimated;

  /// Facture sur estimation.
  double get ratio => real / estimated;

  /// L'estimation couvre moins de la moitié de la facture : le reste de la maison pèse plus que les
  /// clims, rien à corriger sur elles.
  bool get mostlyOther => ratio >= 2;
}

/// Compare l'estimation d'un mois à sa facture ; null sans l'une ou sans l'autre, ou si
/// l'estimation est nulle.
BillCheck? billCheck({required double? pEstimated, required double? pReal}) {
  if (pEstimated == null || pReal == null || pEstimated <= 0 || pReal <= 0) {
    return null;
  }

  return BillCheck(estimated: pEstimated, real: pReal);
}
