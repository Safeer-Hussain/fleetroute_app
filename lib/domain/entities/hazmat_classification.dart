import 'package:equatable/equatable.dart';

enum HazmatClass {
  class1(
    tag: 'HAZMAT_CLASS_1',
    shortLabel: 'Class 1',
    title: 'Explosives',
    placardCode: '1.1',
    restrictsTunnels: true,
    restrictsReservoirs: true,
    restrictsUrbanCores: true,
  ),
  class2(
    tag: 'HAZMAT_CLASS_2',
    shortLabel: 'Class 2',
    title: 'Flammable & Toxic Gases',
    placardCode: '2.1',
    restrictsTunnels: true,
    restrictsReservoirs: false,
    restrictsUrbanCores: true,
  ),
  class3(
    tag: 'HAZMAT_CLASS_3',
    shortLabel: 'Class 3',
    title: 'Flammable Liquids',
    placardCode: '3.0',
    restrictsTunnels: true,
    restrictsReservoirs: true,
    restrictsUrbanCores: true,
  ),
  class4(
    tag: 'HAZMAT_CLASS_4',
    shortLabel: 'Class 4',
    title: 'Flammable Solids',
    placardCode: '4.1',
    restrictsTunnels: true,
    restrictsReservoirs: false,
    restrictsUrbanCores: false,
  ),
  class5(
    tag: 'HAZMAT_CLASS_5',
    shortLabel: 'Class 5',
    title: 'Oxidizers & Organic Peroxides',
    placardCode: '5.1',
    restrictsTunnels: true,
    restrictsReservoirs: true,
    restrictsUrbanCores: true,
  ),
  class6(
    tag: 'HAZMAT_CLASS_6',
    shortLabel: 'Class 6',
    title: 'Toxic & Infectious Substances',
    placardCode: '6.1',
    restrictsTunnels: false,
    restrictsReservoirs: true,
    restrictsUrbanCores: true,
  ),
  class7(
    tag: 'HAZMAT_CLASS_7',
    shortLabel: 'Class 7',
    title: 'Radioactive Materials',
    placardCode: '7.0',
    restrictsTunnels: true,
    restrictsReservoirs: true,
    restrictsUrbanCores: true,
  ),
  class8(
    tag: 'HAZMAT_CLASS_8',
    shortLabel: 'Class 8',
    title: 'Corrosive Substances',
    placardCode: '8.0',
    restrictsTunnels: false,
    restrictsReservoirs: true,
    restrictsUrbanCores: false,
  ),
  class9(
    tag: 'HAZMAT_CLASS_9',
    shortLabel: 'Class 9',
    title: 'Miscellaneous Dangerous Goods',
    placardCode: '9.0',
    restrictsTunnels: false,
    restrictsReservoirs: true,
    restrictsUrbanCores: false,
  );

  final String tag;
  final String shortLabel;
  final String title;
  final String placardCode;
  final bool restrictsTunnels;
  final bool restrictsReservoirs;
  final bool restrictsUrbanCores;

  const HazmatClass({
    required this.tag,
    required this.shortLabel,
    required this.title,
    required this.placardCode,
    required this.restrictsTunnels,
    required this.restrictsReservoirs,
    required this.restrictsUrbanCores,
  });

  String get restrictionSummary {
    final parts = <String>[];
    if (restrictsTunnels) parts.add('Tunnels');
    if (restrictsReservoirs) parts.add('Reservoirs');
    if (restrictsUrbanCores) parts.add('Urban Cores');
    if (parts.isEmpty) return 'Standard Routing';
    return 'Avoids ${parts.join(', ')}';
  }

  static HazmatClass fromTag(String? tag) {
    if (tag == null || tag.isEmpty) return HazmatClass.class3;
    final normalized = tag.trim().toUpperCase();
    for (final value in HazmatClass.values) {
      if (value.tag == normalized) return value;
    }
    return HazmatClass.class3;
  }
}

class HazmatAuditEntry extends Equatable {
  final String id;
  final String routeId;
  final HazmatClass hazmatClass;
  final int violationsCount;
  final double detourDeltaKm;
  final bool fallbackVerified;
  final String bypassSummary;
  final String assessedAt;

  const HazmatAuditEntry({
    required this.id,
    required this.routeId,
    required this.hazmatClass,
    required this.violationsCount,
    required this.detourDeltaKm,
    required this.fallbackVerified,
    required this.bypassSummary,
    required this.assessedAt,
  });

  @override
  List<Object?> get props => [
    id,
    routeId,
    hazmatClass,
    violationsCount,
    detourDeltaKm,
    fallbackVerified,
    bypassSummary,
    assessedAt,
  ];
}
