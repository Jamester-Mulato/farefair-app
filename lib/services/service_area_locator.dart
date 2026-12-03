import 'dart:convert';
import 'dart:typed_data';

import '../data/boundary_names.dart';
import 'boundary_overlay_repository.dart';
import 'place_gazetteer.dart';

/// Which boundary layer a vehicle is priced against.
///
/// Tricycles are licensed per barangay by the city, so a tricycle fare only
/// means something once the app knows the barangay. The other five priced
/// classes — jeepney, multicab, modern PUJ, UV Express and provincial bus —
/// are priced per city or municipality, so their pickup and drop-off resolve
/// to an LGU.
enum ServiceAreaLevel { barangay, lgu }

/// A resolved administrative area for one coordinate.
class ServiceArea {
  const ServiceArea({
    required this.name,
    required this.parentName,
    required this.pcode,
    required this.lguId,
    required this.level,
    this.isPoblacion = false,
    this.placeId,
    this.jurisdictionBarangay,
    this.declaredPlaceId,
    this.declaredPlaceLabel,
  });

  /// Barangay name, or the LGU name for [ServiceAreaLevel.lgu].
  final String name;

  /// Parent LGU name for a barangay; the province for an LGU.
  final String parentName;

  /// PSA/NAMRIA pcode from the COD-AB source.
  final String pcode;

  /// Fare-pack LGU id (`cabadbaran`, `butuan`, …).
  final String lguId;

  final ServiceAreaLevel level;

  /// True for Cabadbaran's Poblacion cluster (the ordinance's "Anywhere in
  /// Poblacion" row).
  final bool isPoblacion;

  /// Printed matrix label the point resolved to (`terminal`, `mahaba_centro`,
  /// …), or null when only the barangay polygon resolved. The fare selector
  /// matches rows on this identity, never on the label text.
  final String? placeId;

  /// Barangay whose COD-AB polygon contains the point. It can differ from the
  /// place: the Land Transport Terminal is its own label but sits inside the
  /// Mabini polygon, which is why [name] carries the printed label.
  final String? jurisdictionBarangay;

  /// Printed place the rider chose for this end (`bugho_bay_ang`), or
  /// `barangay:<slug>` when the row prints the whole barangay. The selector
  /// uses it in place of [placeId], so a choice is priced by exactly the same
  /// row matching as a GPS-resolved place.
  final String? declaredPlaceId;

  /// Printed label for [declaredPlaceId], e.g. `Bugho, Bay-Ang`.
  final String? declaredPlaceLabel;

  /// True when the rider chose this end rather than the GPS resolving it.
  bool get isDeclared => declaredPlaceId != null;

  /// Human label used by the tracking HUD and the receipt, e.g.
  /// `Poblacion 1, Cabadbaran City` or `Butuan City`. A declared place shows
  /// the printed label instead of the barangay.
  String get label {
    final String? chosen = declaredPlaceLabel;
    if (chosen != null) return '$chosen, $parentName';
    return level == ServiceAreaLevel.barangay ? '$name, $parentName' : name;
  }

  /// The same area read through a printed matrix place: the name becomes the
  /// label the ordinance prints, and the polygon barangay is kept as
  /// jurisdiction.
  ServiceArea withPlace(MatrixPlace place) => ServiceArea(
    name: place.label,
    parentName: parentName,
    pcode: pcode,
    lguId: lguId,
    level: level,
    isPoblacion: isPoblacion,
    placeId: place.id,
    jurisdictionBarangay: name,
  );

  /// The same area with the rider's printed-place choice applied, or with the
  /// choice cleared when [placeId] is null. The polygon (and so the
  /// jurisdiction) never changes: a label only decides which printed row
  /// prices the ride.
  ServiceArea withDeclaredPlace(String? placeId, {String? label}) =>
      ServiceArea(
        name: name,
        parentName: parentName,
        pcode: pcode,
        lguId: lguId,
        level: level,
        isPoblacion: isPoblacion,
        placeId: this.placeId,
        jurisdictionBarangay: jurisdictionBarangay,
        declaredPlaceId: placeId,
        declaredPlaceLabel: placeId == null ? null : label,
      );
}

/// Offline point-in-polygon resolver over the bundled COD-AB boundaries.
///
/// The geometry is the same PSA/NAMRIA pack the map draws, parsed once into
/// flat ring arrays. There is no inference here: a coordinate is either inside
/// a ring or it is not, so a fare can always be traced back to a printed
/// barangay or municipal matrix.
class ServiceAreaLocator {
  ServiceAreaLocator._();

  static final ServiceAreaLocator instance = ServiceAreaLocator._();

  List<_Area> _barangays = const <_Area>[];
  List<_Area> _lgus = const <_Area>[];
  Future<bool>? _pending;

  bool get isLoaded => _lgus.isNotEmpty;

  int get barangayCount => _barangays.length;
  int get lguCount => _lgus.length;

  Future<bool> ensureLoaded() {
    if (isLoaded) return Future<bool>.value(true);
    return _pending ??= _load();
  }

  Future<bool> _load() async {
    try {
      final BoundaryOverlays? overlays = await BoundaryOverlayRepository
          .instance
          .load();
      if (overlays == null) return false;
      _lgus = _parse(overlays.lguGeoJson, ServiceAreaLevel.lgu);
      _barangays = _parse(overlays.barangayGeoJson, ServiceAreaLevel.barangay);
      // Best-effort: without the gazetteer a tricycle fix still resolves to
      // its barangay polygon, it just cannot name the printed place.
      await PlaceGazetteer.instance.ensureLoaded();
      return _lgus.isNotEmpty;
    } catch (_) {
      _pending = null;
      return false;
    }
  }

  /// The barangay containing the point, or null outside Cabadbaran.
  ServiceArea? locateBarangay(double lat, double lng) =>
      _locate(_barangays, lat, lng);

  /// The city/municipality containing the point, or null outside the province.
  ServiceArea? locateLgu(double lat, double lng) => _locate(_lgus, lat, lng);

  ServiceArea? locate(ServiceAreaLevel level, double lat, double lng) =>
      level == ServiceAreaLevel.barangay
      ? locateBarangay(lat, lng)
      : locateLgu(lat, lng);

  /// Resolves the point at the level the vehicle is priced against.
  ///
  /// Only the tricycle is barangay-scoped: its tariff is a closed table of
  /// Cabadbaran place pairs. The five road classes — `jeepney`, `multicab`,
  /// `modern-puj`, `uv-express`, `provincial-bus` — resolve to the city or
  /// municipality, because that is the level their guides are written at.
  ServiceArea? locateForVehicle(String vehicleId, double lat, double lng) {
    if (levelForVehicle(vehicleId) == ServiceAreaLevel.lgu) {
      return locateLgu(lat, lng);
    }
    return locateTricycle(lat, lng);
  }

  /// A tricycle fix, resolved in the order the matrix is written:
  ///
  /// 1. a printed place label whose own coordinate covers the fix (terminal,
  ///    hospital, cemetery, …) wins outright;
  /// 2. otherwise the COD-AB barangay polygon supplies the area.
  ///
  /// The polygon never overrides the label. The terminal sits inside Mabini,
  /// but a pickup there is still `Land Transport Terminal`, so the printed row
  /// "Land Transport Terminal → …" stays reachable.
  ServiceArea? locateTricycle(double lat, double lng) {
    final ServiceArea? area = locateBarangay(lat, lng);
    if (area == null) return null;
    final MatrixPlace? place = PlaceGazetteer.instance.nearestExact(lat, lng);
    return place == null ? area : area.withPlace(place);
  }

  /// The five LGU-scoped vehicle ids, in catalog order.
  static const List<String> lguScopedVehicleIds = <String>[
    'jeepney',
    'multicab',
    'modern-puj',
    'uv-express',
    'provincial-bus',
  ];

  static ServiceAreaLevel levelForVehicle(String vehicleId) =>
      vehicleId == 'tricycle'
      ? ServiceAreaLevel.barangay
      : ServiceAreaLevel.lgu;

  ServiceArea? _locate(List<_Area> areas, double lat, double lng) {
    if (!lat.isFinite || !lng.isFinite) return null;
    for (final _Area area in areas) {
      if (area.contains(lat, lng)) return area.area;
    }
    return null;
  }

  static List<_Area> _parse(String payload, ServiceAreaLevel level) {
    final Object? decoded = jsonDecode(payload);
    if (decoded is! Map) return const <_Area>[];
    final Object? features = decoded['features'];
    if (features is! List) return const <_Area>[];

    final List<_Area> out = <_Area>[];
    for (final Object? feature in features) {
      if (feature is! Map) continue;
      final Object? props = feature['properties'];
      final Object? geometry = feature['geometry'];
      if (props is! Map || geometry is! Map) continue;

      // The name always comes from the hardcoded table, joined on the pcode.
      // The polygon is only geometry: a basemap label can be localized,
      // outdated or missing, and a fare must never hang off one.
      final String pcode = (props['pcode'] as String? ?? '').trim();
      final BoundaryName? named = level == ServiceAreaLevel.barangay
          ? barangayNameFor(pcode)
          : lguNameFor(pcode);
      final String name =
          named?.name ?? (props['name'] as String? ?? '').trim();
      if (name.isEmpty) continue;
      final String lguId =
          named?.lguId ?? (props['lgu_id'] as String? ?? '').trim();
      final String parent =
          named?.parentName ??
          (level == ServiceAreaLevel.barangay
              ? ((props['lgu_name'] as String?) ??
                    (props['name'] as String?) ??
                    '')
              : 'Agusan del Norte');
      final List<_Polygon> polygons = _parseGeometry(geometry);
      if (polygons.isEmpty) continue;

      out.add(
        _Area(
          area: ServiceArea(
            name: name,
            parentName: parent,
            pcode: pcode,
            lguId: lguId,
            level: level,
            isPoblacion: named?.isPoblacion ?? false,
          ),
          polygons: polygons,
        ),
      );
    }
    return out;
  }

  static List<_Polygon> _parseGeometry(Map<Object?, Object?> geometry) {
    final Object? type = geometry['type'];
    final Object? coords = geometry['coordinates'];
    if (coords is! List) return const <_Polygon>[];

    List<_Polygon> polygons;
    switch (type) {
      case 'Polygon':
        polygons = <_Polygon>[_polygon(coords)];
      case 'MultiPolygon':
        polygons = <_Polygon>[
          for (final Object? poly in coords)
            if (poly is List) _polygon(poly),
        ];
      default:
        return const <_Polygon>[];
    }
    return <_Polygon>[...polygons]..removeWhere((_Polygon p) => p.isEmpty);
  }

  static _Polygon _polygon(List<Object?> rings) {
    final List<_Ring> parsed = <_Ring>[];
    for (final Object? ring in rings) {
      if (ring is! List) continue;
      final _Ring? built = _Ring.parse(ring);
      if (built != null) parsed.add(built);
    }
    return _Polygon(parsed);
  }
}

/// One polygon: outer ring first, then holes.
class _Polygon {
  _Polygon(this.rings);

  final List<_Ring> rings;

  bool get isEmpty => rings.isEmpty;
}

/// A closed ring stored as flat longitude/latitude arrays plus its own
/// bounding box, so a lookup rejects almost every area with four comparisons.
class _Ring {
  _Ring(this.xs, this.ys, this.minX, this.minY, this.maxX, this.maxY);

  final Float64List xs;
  final Float64List ys;
  final double minX;
  final double minY;
  final double maxX;
  final double maxY;

  static _Ring? parse(List<Object?> positions) {
    final List<double> x = <double>[];
    final List<double> y = <double>[];
    for (final Object? position in positions) {
      if (position is! List || position.length < 2) continue;
      final Object? lng = position[0];
      final Object? lat = position[1];
      if (lng is! num || lat is! num) continue;
      x.add(lng.toDouble());
      y.add(lat.toDouble());
    }
    if (x.length < 3) return null;
    double minX = x.first, maxX = x.first, minY = y.first, maxY = y.first;
    for (int i = 1; i < x.length; i++) {
      if (x[i] < minX) minX = x[i];
      if (x[i] > maxX) maxX = x[i];
      if (y[i] < minY) minY = y[i];
      if (y[i] > maxY) maxY = y[i];
    }
    return _Ring(
      Float64List.fromList(x),
      Float64List.fromList(y),
      minX,
      minY,
      maxX,
      maxY,
    );
  }

  /// Standard even-odd ray casting (lon/lat treated as a plane, which is
  /// accurate at barangay scale).
  bool contains(double lat, double lng) {
    if (lng < minX || lng > maxX || lat < minY || lat > maxY) return false;
    bool inside = false;
    final int count = xs.length;
    for (int i = 0, j = count - 1; i < count; j = i++) {
      final double yi = ys[i];
      final double yj = ys[j];
      if ((yi > lat) == (yj > lat)) continue;
      final double x = (xs[j] - xs[i]) * (lat - yi) / (yj - yi) + xs[i];
      if (lng < x) inside = !inside;
    }
    return inside;
  }
}

class _Area {
  _Area({required this.area, required this.polygons});

  final ServiceArea area;
  final List<_Polygon> polygons;

  bool contains(double lat, double lng) {
    for (final _Polygon polygon in polygons) {
      if (polygon.rings.isEmpty) continue;
      if (!polygon.rings.first.contains(lat, lng)) continue;
      bool inHole = false;
      for (int i = 1; i < polygon.rings.length; i++) {
        if (polygon.rings[i].contains(lat, lng)) {
          inHole = true;
          break;
        }
      }
      if (!inHole) return true;
    }
    return false;
  }
}

/// The pickup and drop-off readings for one trip, plus whether the selected
/// vehicle may be priced over them.
class TripServiceArea {
  const TripServiceArea({
    required this.level,
    required this.vehicleLabel,
    this.pickup,
    this.dropoff,
  });

  final ServiceAreaLevel level;
  final String vehicleLabel;
  final ServiceArea? pickup;
  final ServiceArea? dropoff;

  bool get isComplete => pickup != null && dropoff != null;

  /// True when the trip crosses an LGU boundary (intercity guide applies for
  /// the road classes; never valid for a tricycle).
  bool get crossesLgu =>
      isComplete && pickup!.lguId.isNotEmpty && pickup!.lguId != dropoff!.lguId;

  /// A tricycle may only be priced inside Cabadbaran, and only when the
  /// barangay layer resolved both ends.
  bool get canPrice =>
      isComplete && !(level == ServiceAreaLevel.barangay && crossesLgu);

  /// Rider-facing reason to block the quote, or null when the trip is priceable.
  String? get blockReason {
    if (level == ServiceAreaLevel.barangay) {
      if (pickup == null) {
        return 'Pickup is outside Cabadbaran City. Tricycle fares only cover the '
            'city\'s 31 barangays.';
      }
      if (dropoff == null) {
        return 'Drop-off is outside Cabadbaran City. Tricycle fares only cover '
            'the city\'s 31 barangays.';
      }
    } else {
      if (pickup == null) {
        return 'Pickup is outside Agusan del Norte. No published $vehicleLabel '
            'fare covers that point.';
      }
      if (dropoff == null) {
        return 'Drop-off is outside Agusan del Norte. No published $vehicleLabel '
            'fare covers that point.';
      }
    }
    return null;
  }
}
