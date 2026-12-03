import '../models/city_profile.dart';
import '../models/trip_record.dart';
import 'fare_instrument_catalog.dart';

/// The fare rules a screen may show: passenger bounds, the discount that is
/// actually applied, and the customary leeway.
///
/// Screens read this instead of re-typing "6" or "20%". The discount comes
/// from the active instrument: the 2020 ordinance applies the statutory 20%,
/// while the Commuter matrix prints its own rate (15.38%).
class FarePolicyView {
  const FarePolicyView({
    required this.minPassengers,
    required this.maxPassengers,
    required this.discountRate,
    required this.discountLabel,
    required this.leewayMin,
    required this.leewayMax,
  });

  final int minPassengers;
  final int maxPassengers;
  final double discountRate;
  final String discountLabel;
  final double leewayMin;
  final double leewayMax;

  int get discountPercent => (discountRate * 100).round();

  static FarePolicyView of(CityProfile profile, {required bool driverMode}) {
    final double rate = driverMode
        ? FareInstrumentCatalog.commuter.discountRate
        : FareInstrumentCatalog.lgu.discountRate;
    return FarePolicyView(
      minPassengers: profile.farePolicy.minPassengers,
      maxPassengers: profile.farePolicy.maxPassengers,
      discountRate: rate,
      discountLabel: '${(rate * 100).round()}%',
      leewayMin: profile.farePolicy.customaryLeewayMin,
      leewayMax: profile.farePolicy.customaryLeewayMax,
    );
  }

  static FarePolicyView forTrip(TripRecord trip, CityProfile profile) =>
      of(profile, driverMode: trip.isCommuterMatrix ?? false);
}
