import 'package:flutter/material.dart';

/// The app prices one vehicle class only: the Cabadbaran tricycle.
enum VehicleCategory { tricycle }

class VehicleInfo {
  final VehicleCategory category;
  final String id;
  final String name;
  final String tag;
  final String description;
  final IconData icon;
  final double baseFare;
  final double baseDistanceKm;
  final double perKmRate;
  final double minFare;
  final double maxCustomary;
  final int typicalCapacity;
  final String regulationMatrix;

  const VehicleInfo({
    required this.category,
    required this.id,
    required this.name,
    required this.tag,
    required this.description,
    required this.icon,
    required this.baseFare,
    required this.baseDistanceKm,
    required this.perKmRate,
    required this.minFare,
    required this.maxCustomary,
    required this.typicalCapacity,
    required this.regulationMatrix,
  });

  static const List<VehicleInfo> allVehicles = [
    VehicleInfo(
      category: VehicleCategory.tricycle,
      id: 'tricycle',
      name: 'Tricycle',
      tag: 'Motorized',
      description: 'Standard motorized sidecar tricycle on local city routes',
      icon: Icons.electric_rickshaw,
      baseFare: 15.0,
      baseDistanceKm: 1.0,
      perKmRate: 2.50,
      minFare: 12.0,
      maxCustomary: 65.0,
      typicalCapacity: 4,
      regulationMatrix: 'LGU tricycle fare ordinance (see the active city matrix)',
    ),
  ];

  static VehicleInfo getById(String id) {
    return allVehicles.firstWhere(
      (v) => v.id == id,
      orElse: () => allVehicles.first,
    );
  }
}
