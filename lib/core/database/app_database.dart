import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../constants/app_constants.dart';

class AppDatabase {
  static final AppDatabase instance = AppDatabase._init();
  static Database? _database;

  AppDatabase._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB(AppConstants.databaseName);
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    if (!kIsWeb &&
        (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    String path;
    if (kIsWeb) {
      path = filePath;
    } else {
      final dbFolder = await getApplicationDocumentsDirectory();
      path = p.join(dbFolder.path, filePath);
    }

    return await openDatabase(
      path,
      version: AppConstants.databaseVersion,
      onCreate: _createDB,
      onOpen: (db) async {
        await _ensureHosTables(db);
        await _ensureTollTables(db);
        await _ensureColdChainTables(db);
        await _ensureFuelStationTables(db);
        await _ensureLoadBalancerTables(db);
        await _ensureHazmatTables(db);
      },
    );
  }

  Future<void> _ensureHosTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS driver_hos_records (
        driver_id TEXT PRIMARY KEY,
        driver_name TEXT NOT NULL,
        vehicle_id TEXT NOT NULL,
        current_status TEXT NOT NULL,
        driving_seconds INTEGER NOT NULL,
        on_duty_seconds INTEGER NOT NULL,
        seconds_until_break INTEGER NOT NULL,
        break_duration_seconds INTEGER NOT NULL,
        last_status_change TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS rest_stops (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        highway TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        amenities TEXT NOT NULL,
        available_truck_bays INTEGER NOT NULL
      )
    ''');

    await _seedHosData(db);
  }

  Future<void> _ensureTollTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS toll_barriers (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        highway TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        barrier_type TEXT NOT NULL,
        fee_two_axle REAL NOT NULL,
        fee_three_axle REAL NOT NULL,
        fee_four_axle_plus REAL NOT NULL,
        customs_clearance_fee REAL NOT NULL,
        accepts_electronic_toll INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS route_toll_estimates (
        route_id TEXT PRIMARY KEY,
        axle_tier TEXT NOT NULL,
        total_toll_fees REAL NOT NULL,
        total_customs_fees REAL NOT NULL,
        total_discounts REAL NOT NULL,
        net_total_fee REAL NOT NULL,
        barriers_json TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await _seedTollData(db);
  }

  Future<void> _seedTollData(Database db) async {
    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM toll_barriers'),
    );
    if (count == null || count == 0) {
      final initialTollBarriers = [
        {
          'id': 'TB-001',
          'name': 'M-2 Ravi Main Toll Plaza',
          'highway': 'M-2 Motorway Km 0',
          'latitude': 31.6020,
          'longitude': 74.2750,
          'barrier_type': 'HIGHWAY_TOLL',
          'fee_two_axle': 240.0,
          'fee_three_axle': 480.0,
          'fee_four_axle_plus': 950.0,
          'customs_clearance_fee': 0.0,
          'accepts_electronic_toll': 1,
        },
        {
          'id': 'TB-002',
          'name': 'M-2 Sukheke Express Toll Barrier',
          'highway': 'M-2 Motorway Km 87',
          'latitude': 31.8690,
          'longitude': 73.5150,
          'barrier_type': 'HIGHWAY_TOLL',
          'fee_two_axle': 280.0,
          'fee_three_axle': 520.0,
          'fee_four_axle_plus': 1050.0,
          'customs_clearance_fee': 0.0,
          'accepts_electronic_toll': 1,
        },
        {
          'id': 'TB-003',
          'name': 'N-5 Kala Shah Kaku Toll Terminal',
          'highway': 'Grand Trunk Road (N-5) Km 19',
          'latitude': 31.7250,
          'longitude': 74.2670,
          'barrier_type': 'HIGHWAY_TOLL',
          'fee_two_axle': 150.0,
          'fee_three_axle': 300.0,
          'fee_four_axle_plus': 600.0,
          'customs_clearance_fee': 0.0,
          'accepts_electronic_toll': 1,
        },
        {
          'id': 'TB-004',
          'name': 'Lahore Ring Road Southern Toll Barrier',
          'highway': 'L-20 Ring Road Km 12',
          'latitude': 31.4280,
          'longitude': 74.2380,
          'barrier_type': 'HIGHWAY_TOLL',
          'fee_two_axle': 120.0,
          'fee_three_axle': 250.0,
          'fee_four_axle_plus': 500.0,
          'customs_clearance_fee': 0.0,
          'accepts_electronic_toll': 1,
        },
        {
          'id': 'TB-005',
          'name': 'M-3 Sheikhupura Interchange Toll Gate',
          'highway': 'M-3 Motorway Km 32',
          'latitude': 31.7100,
          'longitude': 73.9800,
          'barrier_type': 'HIGHWAY_TOLL',
          'fee_two_axle': 210.0,
          'fee_three_axle': 420.0,
          'fee_four_axle_plus': 850.0,
          'customs_clearance_fee': 0.0,
          'accepts_electronic_toll': 1,
        },
        {
          'id': 'TB-006',
          'name': 'Punjab-KP Provincial Border Customs Post',
          'highway': 'N-5 Attock Khairabad Bridge',
          'latitude': 33.8990,
          'longitude': 72.2410,
          'barrier_type': 'BORDER_CUSTOMS',
          'fee_two_axle': 300.0,
          'fee_three_axle': 600.0,
          'fee_four_axle_plus': 1200.0,
          'customs_clearance_fee': 1500.0,
          'accepts_electronic_toll': 1,
        },
        {
          'id': 'TB-007',
          'name': 'Sundar Industrial Estate Customs Clearance Node',
          'highway': 'Multan Road Km 38',
          'latitude': 31.2880,
          'longitude': 74.1820,
          'barrier_type': 'BORDER_CUSTOMS',
          'fee_two_axle': 200.0,
          'fee_three_axle': 400.0,
          'fee_four_axle_plus': 800.0,
          'customs_clearance_fee': 1250.0,
          'accepts_electronic_toll': 1,
        },
      ];

      for (final tb in initialTollBarriers) {
        await db.insert(
          'toll_barriers',
          tb,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    }
  }

  Future<void> _ensureColdChainTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS temperature_excursions (
        id TEXT PRIMARY KEY,
        vehicle_id TEXT NOT NULL,
        vehicle_name TEXT NOT NULL,
        route_id TEXT NOT NULL,
        recorded_temp_c REAL NOT NULL,
        threshold_temp_c REAL NOT NULL,
        start_time TEXT NOT NULL,
        end_time TEXT,
        duration_seconds INTEGER NOT NULL,
        severity TEXT NOT NULL,
        notes TEXT,
        is_acknowledged INTEGER NOT NULL
      )
    ''');

    await _seedColdChainData(db);
  }

  Future<void> _seedColdChainData(Database db) async {
    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM temperature_excursions'),
    );
    if (count == null || count == 0) {
      final initialExcursions = [
        {
          'id': 'EXC-2026-001',
          'vehicle_id': 'VH-105',
          'vehicle_name': 'ThermoKing Reefer Express',
          'route_id': 'RT-205',
          'recorded_temp_c': -12.1,
          'threshold_temp_c': -15.0,
          'start_time': '2026-11-18T10:15:00',
          'end_time': null,
          'duration_seconds': 420,
          'severity': 'WARNING',
          'notes': 'Reefer secondary evaporator coil sensor anomaly. Compressor cycle elevated.',
          'is_acknowledged': 0,
        },
        {
          'id': 'EXC-2026-002',
          'vehicle_id': 'VH-102',
          'vehicle_name': 'Scania R500 Pharma Cold-Chain',
          'route_id': 'RT-202',
          'recorded_temp_c': -8.4,
          'threshold_temp_c': -15.0,
          'start_time': '2026-11-17T14:20:00',
          'end_time': '2026-11-17T14:32:00',
          'duration_seconds': 720,
          'severity': 'CRITICAL',
          'notes': 'Cargo door unsealed during Gulberg distribution offload. Reefer unit restored -18.4°C.',
          'is_acknowledged': 1,
        },
        {
          'id': 'EXC-2026-003',
          'vehicle_id': 'VH-110',
          'vehicle_name': 'Carrier Transicold Transit Van',
          'route_id': 'RT-210',
          'recorded_temp_c': -14.2,
          'threshold_temp_c': -15.0,
          'start_time': '2026-11-16T09:00:00',
          'end_time': '2026-11-16T09:04:00',
          'duration_seconds': 240,
          'severity': 'WARNING',
          'notes': 'Brief defrost cycle during highway cruising. Temperature normalized promptly.',
          'is_acknowledged': 1,
        },
      ];

      for (final exc in initialExcursions) {
        await db.insert(
          'temperature_excursions',
          exc,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    }
  }

  Future<void> _ensureFuelStationTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS fuel_stations (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        highway TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        brand TEXT NOT NULL,
        diesel_price REAL NOT NULL,
        baseline_price REAL NOT NULL,
        amenities TEXT NOT NULL,
        has_truck_bays INTEGER NOT NULL
      )
    ''');

    await _seedFuelStationData(db);
  }

  Future<void> _seedFuelStationData(Database db) async {
    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM fuel_stations'),
    );
    if (count == null || count == 0) {
      final initialStations = [
        {
          'id': 'FS-001',
          'name': 'Taj Gasoline Highway Express Depot',
          'highway': 'Multan Road Km 28',
          'latitude': 31.3650,
          'longitude': 74.2180,
          'brand': 'Taj Gasoline',
          'diesel_price': 261.20,
          'baseline_price': 278.00,
          'amenities': jsonEncode([
            'HIGH_SPEED_PUMPS',
            'TRUCK_PARKING',
            'DRIVER_LOUNGE',
            '24_7_CANTEEN',
            'DEF_FLUID_DISPENSER',
          ]),
          'has_truck_bays': 1,
        },
        {
          'id': 'FS-002',
          'name': 'PSO Platinum Commercial Fleet Stop',
          'highway': 'M-2 Motorway Km 22',
          'latitude': 31.5450,
          'longitude': 74.2250,
          'brand': 'PSO',
          'diesel_price': 264.50,
          'baseline_price': 278.00,
          'amenities': jsonEncode([
            'HIGH_SPEED_PUMPS',
            'TRUCK_PARKING',
            'TIRE_SERVICE',
            'CANTEEN',
          ]),
          'has_truck_bays': 1,
        },
        {
          'id': 'FS-003',
          'name': 'Shell Commercial Fleet Hub',
          'highway': 'Grand Trunk Road (N-5) Km 16',
          'latitude': 31.6850,
          'longitude': 74.2950,
          'brand': 'Shell Express',
          'diesel_price': 268.00,
          'baseline_price': 278.00,
          'amenities': jsonEncode([
            'HIGH_SPEED_PUMPS',
            'TRUCK_PARKING',
            'LUBRICANT_EXCHANGE',
          ]),
          'has_truck_bays': 1,
        },
        {
          'id': 'FS-004',
          'name': 'Total Parco Expressway Freight Oasis',
          'highway': 'Lahore Ring Road Southern Loop',
          'latitude': 31.4350,
          'longitude': 74.2580,
          'brand': 'Total Parco',
          'diesel_price': 263.80,
          'baseline_price': 278.00,
          'amenities': jsonEncode([
            'HIGH_SPEED_PUMPS',
            'TRUCK_PARKING',
            'DRIVER_CAFE',
          ]),
          'has_truck_bays': 1,
        },
        {
          'id': 'FS-005',
          'name': 'Attock Petroleum Heavy Truck Depot',
          'highway': 'Sundar-Raiwind Industrial Corridor Km 14',
          'latitude': 31.3120,
          'longitude': 74.1950,
          'brand': 'Attock Petroleum',
          'diesel_price': 262.50,
          'baseline_price': 278.00,
          'amenities': jsonEncode([
            'HIGH_SPEED_PUMPS',
            'OVERNIGHT_PARKING',
            'TIRE_GAUGE_CALIBRATOR',
          ]),
          'has_truck_bays': 1,
        },
        {
          'id': 'FS-006',
          'name': 'Byco Petroleum Commercial Bunkering',
          'highway': 'Sheikhupura Road M-3 Connector',
          'latitude': 31.7200,
          'longitude': 73.9950,
          'brand': 'Byco Bunkering',
          'diesel_price': 265.90,
          'baseline_price': 278.00,
          'amenities': jsonEncode([
            'HIGH_SPEED_PUMPS',
            'TRUCK_SCALES',
            'DRIVER_RESTROOMS',
          ]),
          'has_truck_bays': 0,
        },
        {
          'id': 'FS-007',
          'name': 'Hascol Express Corridor Fuel Terminal',
          'highway': 'Ferozepur Road Km 31',
          'latitude': 31.3500,
          'longitude': 74.3800,
          'brand': 'Hascol Express',
          'diesel_price': 270.00,
          'baseline_price': 278.00,
          'amenities': jsonEncode(['HIGH_SPEED_PUMPS', 'TRUCK_PARKING']),
          'has_truck_bays': 1,
        },
      ];

      for (final st in initialStations) {
        await db.insert(
          'fuel_stations',
          st,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    }
  }

  static const List<Map<String, dynamic>> defaultFreightDepotSeeds = [
    {
      'id': 'DEP-001',
      'name': 'Thokar Main Freight Terminal',
      'region': 'West M-2 Gateway Corridor',
      'latitude': 31.4700,
      'longitude': 74.2720,
      'total_bay_capacity': 18,
      'available_idle_trucks': 9,
      'pending_waybills': 3,
      'baseline_deadhead_km': 46.0,
    },
    {
      'id': 'DEP-002',
      'name': 'Sundar Industrial Cargo Hub',
      'region': 'South Heavy Manufacturing',
      'latitude': 31.2820,
      'longitude': 74.1750,
      'total_bay_capacity': 14,
      'available_idle_trucks': 1,
      'pending_waybills': 6,
      'baseline_deadhead_km': 68.0,
    },
    {
      'id': 'DEP-003',
      'name': 'Shahdara N-5 Logistics Plaza',
      'region': 'North Trunk Road Hub',
      'latitude': 31.6220,
      'longitude': 74.2890,
      'total_bay_capacity': 16,
      'available_idle_trucks': 7,
      'pending_waybills': 2,
      'baseline_deadhead_km': 44.0,
    },
    {
      'id': 'DEP-004',
      'name': 'Kot Lakhpat Dry Port Terminal',
      'region': 'Central Rail & Express Hub',
      'latitude': 31.4420,
      'longitude': 74.3310,
      'total_bay_capacity': 15,
      'available_idle_trucks': 2,
      'pending_waybills': 7,
      'baseline_deadhead_km': 58.0,
    },
    {
      'id': 'DEP-005',
      'name': 'Eastern Ring Cold Terminal',
      'region': 'L-20 Airport Freight Belt',
      'latitude': 31.5150,
      'longitude': 74.4150,
      'total_bay_capacity': 12,
      'available_idle_trucks': 3,
      'pending_waybills': 3,
      'baseline_deadhead_km': 40.0,
    },
  ];

  Future<void> _ensureLoadBalancerTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS freight_depots (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        region TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        total_bay_capacity INTEGER NOT NULL,
        available_idle_trucks INTEGER NOT NULL,
        pending_waybills INTEGER NOT NULL,
        baseline_deadhead_km REAL NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS load_balance_transfers (
        id TEXT PRIMARY KEY,
        source_depot_id TEXT NOT NULL,
        target_depot_id TEXT NOT NULL,
        trucks_moved INTEGER NOT NULL,
        deadhead_saved_km REAL NOT NULL,
        applied_at TEXT NOT NULL
      )
    ''');

    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM freight_depots'),
    );
    if (count == null || count == 0) {
      for (final depot in defaultFreightDepotSeeds) {
        await db.insert(
          'freight_depots',
          depot,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    }
  }

  static List<Map<String, dynamic>> defaultHazmatZoneSeeds() => [
    {
      'id': 'HZ-TUN-01',
      'name': 'Kalma Underpass & Canal Residential Tunnel',
      'zone_type': 'RESIDENTIAL_TUNNEL',
      'description': 'Enclosed multi-lane underpass beneath high-density residential corridor; zero blast ventilation margin.',
      'polygon_json': jsonEncode([
        {'lat': 31.4860, 'lng': 74.3000},
        {'lat': 31.4990, 'lng': 74.3000},
        {'lat': 31.4990, 'lng': 74.3180},
        {'lat': 31.4860, 'lng': 74.3180},
      ]),
      'restricted_classes_json': jsonEncode([
        'HAZMAT_CLASS_1',
        'HAZMAT_CLASS_2',
        'HAZMAT_CLASS_3',
        'HAZMAT_CLASS_4',
        'HAZMAT_CLASS_5',
        'HAZMAT_CLASS_7',
      ]),
      'bypass_corridor_name': 'Outer Canal North Highway Bypass',
      'bypass_waypoints_json': jsonEncode([
        {'lat': 31.5250, 'lng': 74.2700},
        {'lat': 31.5310, 'lng': 74.3360},
      ]),
    },
    {
      'id': 'HZ-URB-01',
      'name': 'Liberty-Model Town Congested Urban Core',
      'zone_type': 'CONGESTED_URBAN_CORE',
      'description': 'Peak commercial pedestrian core restricted for explosive, flammable, toxic, and radioactive freight.',
      'polygon_json': jsonEncode([
        {'lat': 31.4700, 'lng': 74.3280},
        {'lat': 31.4880, 'lng': 74.3280},
        {'lat': 31.4880, 'lng': 74.3490},
        {'lat': 31.4700, 'lng': 74.3490},
      ]),
      'restricted_classes_json': jsonEncode([
        'HAZMAT_CLASS_1',
        'HAZMAT_CLASS_2',
        'HAZMAT_CLASS_3',
        'HAZMAT_CLASS_5',
        'HAZMAT_CLASS_6',
        'HAZMAT_CLASS_7',
      ]),
      'bypass_corridor_name': 'L-20 Eastern Ring Road Freight Bypass',
      'bypass_waypoints_json': jsonEncode([
        {'lat': 31.5120, 'lng': 74.3750},
        {'lat': 31.4460, 'lng': 74.3720},
      ]),
    },
    {
      'id': 'HZ-RES-01',
      'name': 'BRB-Lahore Aquifer & Water Reservoir Zone',
      'zone_type': 'WATER_RESERVOIR',
      'description': 'Protected municipal drinking water watershed; strict containment exclusion for liquid, toxic, and corrosive loads.',
      'polygon_json': jsonEncode([
        {'lat': 31.3500, 'lng': 74.2380},
        {'lat': 31.3750, 'lng': 74.2380},
        {'lat': 31.3750, 'lng': 74.2680},
        {'lat': 31.3500, 'lng': 74.2680},
      ]),
      'restricted_classes_json': jsonEncode([
        'HAZMAT_CLASS_1',
        'HAZMAT_CLASS_3',
        'HAZMAT_CLASS_5',
        'HAZMAT_CLASS_6',
        'HAZMAT_CLASS_7',
        'HAZMAT_CLASS_8',
        'HAZMAT_CLASS_9',
      ]),
      'bypass_corridor_name': 'Southern Ring Road Watershed Bypass',
      'bypass_waypoints_json': jsonEncode([
        {'lat': 31.4200, 'lng': 74.2100},
        {'lat': 31.3450, 'lng': 74.1700},
      ]),
    },
    {
      'id': 'HZ-TUN-02',
      'name': 'Mall Road Heritage & Underpass Tunnel',
      'zone_type': 'RESIDENTIAL_TUNNEL',
      'description': 'Sub-surface civic tunnel with heritage structures above; restricted for volatile and pressurized tankers.',
      'polygon_json': jsonEncode([
        {'lat': 31.5560, 'lng': 74.3200},
        {'lat': 31.5720, 'lng': 74.3200},
        {'lat': 31.5720, 'lng': 74.3450},
        {'lat': 31.5560, 'lng': 74.3450},
      ]),
      'restricted_classes_json': jsonEncode([
        'HAZMAT_CLASS_1',
        'HAZMAT_CLASS_2',
        'HAZMAT_CLASS_3',
        'HAZMAT_CLASS_4',
        'HAZMAT_CLASS_5',
        'HAZMAT_CLASS_7',
      ]),
      'bypass_corridor_name': 'Jail-Canal South Perimeter Detour',
      'bypass_waypoints_json': jsonEncode([
        {'lat': 31.5450, 'lng': 74.3100},
        {'lat': 31.5450, 'lng': 74.3550},
      ]),
    },
    {
      'id': 'HZ-URB-02',
      'name': 'Walled City & Shahdara Dense Urban Core',
      'zone_type': 'CONGESTED_URBAN_CORE',
      'description': 'Historic high-density urban core prohibiting heavy hazardous cargo transit during all operational hours.',
      'polygon_json': jsonEncode([
        {'lat': 31.5780, 'lng': 74.2980},
        {'lat': 31.6020, 'lng': 74.2980},
        {'lat': 31.6020, 'lng': 74.3300},
        {'lat': 31.5780, 'lng': 74.3300},
      ]),
      'restricted_classes_json': jsonEncode([
        'HAZMAT_CLASS_1',
        'HAZMAT_CLASS_2',
        'HAZMAT_CLASS_3',
        'HAZMAT_CLASS_5',
        'HAZMAT_CLASS_6',
        'HAZMAT_CLASS_7',
      ]),
      'bypass_corridor_name': 'M-2/N-5 Ravi Freight Connector',
      'bypass_waypoints_json': jsonEncode([
        {'lat': 31.5750, 'lng': 74.2850},
        {'lat': 31.6220, 'lng': 74.2890},
      ]),
    },
    {
      'id': 'HZ-RES-02',
      'name': 'Ravi Riverbed Municipal Wellfield Reservoir',
      'zone_type': 'WATER_RESERVOIR',
      'description': 'Primary river extraction basin and aquifer recharge zone protected against hazardous chemical spills.',
      'polygon_json': jsonEncode([
        {'lat': 31.5950, 'lng': 74.2500},
        {'lat': 31.6150, 'lng': 74.2500},
        {'lat': 31.6150, 'lng': 74.2750},
        {'lat': 31.5950, 'lng': 74.2750},
      ]),
      'restricted_classes_json': jsonEncode([
        'HAZMAT_CLASS_1',
        'HAZMAT_CLASS_3',
        'HAZMAT_CLASS_5',
        'HAZMAT_CLASS_6',
        'HAZMAT_CLASS_7',
        'HAZMAT_CLASS_8',
        'HAZMAT_CLASS_9',
      ]),
      'bypass_corridor_name': 'M-2 Western Outer Highway Bypass',
      'bypass_waypoints_json': jsonEncode([
        {'lat': 31.5880, 'lng': 74.2360},
        {'lat': 31.6250, 'lng': 74.2420},
      ]),
    },
  ];

  Future<void> _ensureHazmatTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS hazmat_restriction_zones (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        zone_type TEXT NOT NULL,
        description TEXT NOT NULL,
        polygon_json TEXT NOT NULL,
        restricted_classes_json TEXT NOT NULL,
        bypass_corridor_name TEXT NOT NULL,
        bypass_waypoints_json TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS route_hazmat_assignments (
        route_id TEXT PRIMARY KEY,
        hazmat_class TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS hazmat_compliance_audits (
        id TEXT PRIMARY KEY,
        route_id TEXT NOT NULL,
        hazmat_class TEXT NOT NULL,
        violations_count INTEGER NOT NULL,
        detour_delta_km REAL NOT NULL,
        fallback_verified INTEGER NOT NULL,
        bypass_summary TEXT NOT NULL,
        assessed_at TEXT NOT NULL
      )
    ''');

    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM hazmat_restriction_zones'),
    );
    if (count == null || count == 0) {
      for (final zone in defaultHazmatZoneSeeds()) {
        await db.insert(
          'hazmat_restriction_zones',
          zone,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    }
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE vehicles (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        plate_number TEXT NOT NULL,
        type TEXT NOT NULL,
        driver_name TEXT NOT NULL,
        driver_avatar TEXT NOT NULL,
        current_lat REAL NOT NULL,
        current_lng REAL NOT NULL,
        speed_kmh REAL NOT NULL,
        heading_deg REAL NOT NULL,
        fuel_level REAL NOT NULL,
        battery_soc REAL NOT NULL,
        cargo_temp_c REAL NOT NULL,
        target_temp_c REAL NOT NULL,
        status TEXT NOT NULL,
        assigned_route_id TEXT NOT NULL,
        route_completion_pct REAL NOT NULL,
        has_active_dtc INTEGER NOT NULL,
        tire_pressure_fl REAL NOT NULL,
        tire_pressure_fr REAL NOT NULL,
        tire_pressure_rl REAL NOT NULL,
        tire_pressure_rr REAL NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE routes (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        vehicle_id TEXT NOT NULL,
        origin_name TEXT NOT NULL,
        origin_lat REAL NOT NULL,
        origin_lng REAL NOT NULL,
        destination_name TEXT NOT NULL,
        destination_lat REAL NOT NULL,
        destination_lng REAL NOT NULL,
        total_distance_km REAL NOT NULL,
        optimized_distance_km REAL NOT NULL,
        fuel_saved_liters REAL NOT NULL,
        minutes_saved INTEGER NOT NULL,
        is_optimized INTEGER NOT NULL,
        status TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE waybill_stops (
        id TEXT PRIMARY KEY,
        route_id TEXT NOT NULL,
        sequence_order INTEGER NOT NULL,
        stop_name TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        cargo_description TEXT NOT NULL,
        weight_kg REAL NOT NULL,
        priority TEXT NOT NULL,
        status TEXT NOT NULL,
        recipient_name TEXT,
        recipient_signature_svg TEXT,
        delivered_at TEXT,
        exception_reason TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE dtc_faults (
        id TEXT PRIMARY KEY,
        vehicle_id TEXT NOT NULL,
        code TEXT NOT NULL,
        title TEXT NOT NULL,
        severity TEXT NOT NULL,
        system TEXT NOT NULL,
        status TEXT NOT NULL,
        logged_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE ai_dispatch_logs (
        id TEXT PRIMARY KEY,
        role TEXT NOT NULL,
        content TEXT NOT NULL,
        timestamp TEXT NOT NULL
      )
    ''');

    await _ensureHosTables(db);
    await _ensureTollTables(db);
    await _ensureColdChainTables(db);
    await _ensureFuelStationTables(db);
    await _ensureLoadBalancerTables(db);
    await _ensureHazmatTables(db);
    await seedInitialData(db);
  }

  Future<void> seedInitialData(Database db) async {
    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM vehicles'),
    );
    if (count != null && count > 0) return;

    // 12 Fleet Vehicles across Lahore Freight Network
    final initialVehicles = [
      {
        'id': 'VH-101',
        'name': 'Volvo FH16 Globetrotter',
        'plate_number': 'LHR-8842',
        'type': 'SEMI_TRUCK',
        'driver_name': 'Tariq Mehmood',
        'driver_avatar': 'assets/images/driver_avatar.png',
        'current_lat': 31.4820,
        'current_lng': 74.2980,
        'speed_kmh': 68.5,
        'heading_deg': 45.0,
        'fuel_level': 74.0,
        'battery_soc': 94.0,
        'cargo_temp_c': 21.0,
        'target_temp_c': 20.0,
        'status': 'IN_TRANSIT',
        'assigned_route_id': 'RT-201',
        'route_completion_pct': 42.0,
        'has_active_dtc': 0,
        'tire_pressure_fl': 34.2,
        'tire_pressure_fr': 34.0,
        'tire_pressure_rl': 35.8,
        'tire_pressure_rr': 35.5,
      },
      {
        'id': 'VH-102',
        'name': 'Scania R500 Pharma Cold-Chain',
        'plate_number': 'LHR-5120',
        'type': 'COLD_CHAIN_VAN',
        'driver_name': 'Rashid Qureshi',
        'driver_avatar': 'assets/images/driver_avatar.png',
        'current_lat': 31.5497,
        'current_lng': 74.3436,
        'speed_kmh': 54.0,
        'heading_deg': 120.0,
        'fuel_level': 61.5,
        'battery_soc': 88.0,
        'cargo_temp_c': -18.4,
        'target_temp_c': -20.0,
        'status': 'COLD_CHAIN_TRANSIT',
        'assigned_route_id': 'RT-202',
        'route_completion_pct': 68.0,
        'has_active_dtc': 1,
        'tire_pressure_fl': 32.8,
        'tire_pressure_fr': 33.1,
        'tire_pressure_rl': 34.5,
        'tire_pressure_rr': 34.2,
      },
      {
        'id': 'VH-103',
        'name': 'Mercedes Actros 2645 Heavy',
        'plate_number': 'ICT-9912',
        'type': 'SEMI_TRUCK',
        'driver_name': 'Zahid Bilal',
        'driver_avatar': 'assets/images/driver_avatar.png',
        'current_lat': 31.4280,
        'current_lng': 74.2250,
        'speed_kmh': 72.0,
        'heading_deg': 210.0,
        'fuel_level': 82.0,
        'battery_soc': 96.0,
        'cargo_temp_c': 24.0,
        'target_temp_c': 25.0,
        'status': 'IN_TRANSIT',
        'assigned_route_id': 'RT-203',
        'route_completion_pct': 30.0,
        'has_active_dtc': 0,
        'tire_pressure_fl': 35.0,
        'tire_pressure_fr': 35.0,
        'tire_pressure_rl': 36.2,
        'tire_pressure_rr': 36.0,
      },
      {
        'id': 'VH-104',
        'name': 'BYD T9 Electric Express',
        'plate_number': 'LHR-3041',
        'type': 'ELECTRIC_COURIER',
        'driver_name': 'Kamran Akram',
        'driver_avatar': 'assets/images/driver_avatar.png',
        'current_lat': 31.5204,
        'current_lng': 74.3587,
        'speed_kmh': 42.0,
        'heading_deg': 340.0,
        'fuel_level': 100.0,
        'battery_soc': 79.5,
        'cargo_temp_c': 22.0,
        'target_temp_c': 22.0,
        'status': 'IN_TRANSIT',
        'assigned_route_id': 'RT-204',
        'route_completion_pct': 85.0,
        'has_active_dtc': 0,
        'tire_pressure_fl': 33.5,
        'tire_pressure_fr': 33.5,
        'tire_pressure_rl': 34.0,
        'tire_pressure_rr': 34.0,
      },
      {
        'id': 'VH-105',
        'name': 'ThermoKing Reefer Express',
        'plate_number': 'KHI-7721',
        'type': 'COLD_CHAIN_VAN',
        'driver_name': 'Imran Farooq',
        'driver_avatar': 'assets/images/driver_avatar.png',
        'current_lat': 31.5710,
        'current_lng': 74.3120,
        'speed_kmh': 12.0,
        'heading_deg': 90.0,
        'fuel_level': 45.0,
        'battery_soc': 82.0,
        'cargo_temp_c': -12.1,
        'target_temp_c': -18.0,
        'status': 'DELAYED',
        'assigned_route_id': 'RT-205',
        'route_completion_pct': 55.0,
        'has_active_dtc': 1,
        'tire_pressure_fl': 31.0,
        'tire_pressure_fr': 31.2,
        'tire_pressure_rl': 33.0,
        'tire_pressure_rr': 32.8,
      },
      {
        'id': 'VH-106',
        'name': 'Isuzu Forward FTR 850',
        'plate_number': 'LHR-1988',
        'type': 'SEMI_TRUCK',
        'driver_name': 'Nawaz Shah',
        'driver_avatar': 'assets/images/driver_avatar.png',
        'current_lat': 31.4700,
        'current_lng': 74.2720,
        'speed_kmh': 0.0,
        'heading_deg': 0.0,
        'fuel_level': 95.0,
        'battery_soc': 98.0,
        'cargo_temp_c': 20.0,
        'target_temp_c': 20.0,
        'status': 'IDLE_DEPOT',
        'assigned_route_id': 'RT-206',
        'route_completion_pct': 0.0,
        'has_active_dtc': 0,
        'tire_pressure_fl': 34.0,
        'tire_pressure_fr': 34.0,
        'tire_pressure_rl': 35.0,
        'tire_pressure_rr': 35.0,
      },
      {
        'id': 'VH-107',
        'name': 'Hino 500 Series Heavy Hauler',
        'plate_number': 'FSD-4389',
        'type': 'SEMI_TRUCK',
        'driver_name': 'Saeed Anwar',
        'driver_avatar': 'assets/images/driver_avatar.png',
        'current_lat': 31.3910,
        'current_lng': 74.1950,
        'speed_kmh': 62.0,
        'heading_deg': 180.0,
        'fuel_level': 53.0,
        'battery_soc': 91.0,
        'cargo_temp_c': 22.5,
        'target_temp_c': 20.0,
        'status': 'IN_TRANSIT',
        'assigned_route_id': 'RT-207',
        'route_completion_pct': 25.0,
        'has_active_dtc': 0,
        'tire_pressure_fl': 34.5,
        'tire_pressure_fr': 34.5,
        'tire_pressure_rl': 35.2,
        'tire_pressure_rr': 35.0,
      },
      {
        'id': 'VH-108',
        'name': 'MAN TGX 18.500 EfficientLine',
        'plate_number': 'LHR-6119',
        'type': 'SEMI_TRUCK',
        'driver_name': 'Waqas Bhatti',
        'driver_avatar': 'assets/images/driver_avatar.png',
        'current_lat': 31.6150,
        'current_lng': 74.2850,
        'speed_kmh': 75.0,
        'heading_deg': 315.0,
        'fuel_level': 68.0,
        'battery_soc': 95.0,
        'cargo_temp_c': 19.5,
        'target_temp_c': 20.0,
        'status': 'IN_TRANSIT',
        'assigned_route_id': 'RT-208',
        'route_completion_pct': 70.0,
        'has_active_dtc': 0,
        'tire_pressure_fl': 34.0,
        'tire_pressure_fr': 34.1,
        'tire_pressure_rl': 35.5,
        'tire_pressure_rr': 35.5,
      },
      {
        'id': 'VH-109',
        'name': 'Foton eAumark Electric City',
        'plate_number': 'LHR-7290',
        'type': 'ELECTRIC_COURIER',
        'driver_name': 'Bilal Siddiqui',
        'driver_avatar': 'assets/images/driver_avatar.png',
        'current_lat': 31.4680,
        'current_lng': 74.3850,
        'speed_kmh': 38.0,
        'heading_deg': 90.0,
        'fuel_level': 100.0,
        'battery_soc': 64.0,
        'cargo_temp_c': 21.0,
        'target_temp_c': 21.0,
        'status': 'IN_TRANSIT',
        'assigned_route_id': 'RT-209',
        'route_completion_pct': 90.0,
        'has_active_dtc': 0,
        'tire_pressure_fl': 33.2,
        'tire_pressure_fr': 33.0,
        'tire_pressure_rl': 34.0,
        'tire_pressure_rr': 34.1,
      },
      {
        'id': 'VH-110',
        'name': 'Carrier Transicold Transit Van',
        'plate_number': 'RWP-2108',
        'type': 'COLD_CHAIN_VAN',
        'driver_name': 'Asif Javed',
        'driver_avatar': 'assets/images/driver_avatar.png',
        'current_lat': 31.5050,
        'current_lng': 74.3210,
        'speed_kmh': 49.0,
        'heading_deg': 270.0,
        'fuel_level': 58.0,
        'battery_soc': 89.0,
        'cargo_temp_c': -21.0,
        'target_temp_c': -20.0,
        'status': 'COLD_CHAIN_TRANSIT',
        'assigned_route_id': 'RT-210',
        'route_completion_pct': 50.0,
        'has_active_dtc': 0,
        'tire_pressure_fl': 33.8,
        'tire_pressure_fr': 33.9,
        'tire_pressure_rl': 34.7,
        'tire_pressure_rr': 34.5,
      },
      {
        'id': 'VH-111',
        'name': 'JAC N-Series Heavy Cargo',
        'plate_number': 'LHR-9011',
        'type': 'SEMI_TRUCK',
        'driver_name': 'Hamza Sheikh',
        'driver_avatar': 'assets/images/driver_avatar.png',
        'current_lat': 31.4720,
        'current_lng': 74.2750,
        'speed_kmh': 0.0,
        'heading_deg': 0.0,
        'fuel_level': 88.0,
        'battery_soc': 96.0,
        'cargo_temp_c': 20.0,
        'target_temp_c': 20.0,
        'status': 'IDLE_DEPOT',
        'assigned_route_id': 'RT-211',
        'route_completion_pct': 0.0,
        'has_active_dtc': 0,
        'tire_pressure_fl': 34.0,
        'tire_pressure_fr': 34.0,
        'tire_pressure_rl': 35.0,
        'tire_pressure_rr': 35.0,
      },
      {
        'id': 'VH-112',
        'name': 'DAF XF 480 Super Space',
        'plate_number': 'LHR-4433',
        'type': 'SEMI_TRUCK',
        'driver_name': 'Zulqarnain Haider',
        'driver_avatar': 'assets/images/driver_avatar.png',
        'current_lat': 31.5920,
        'current_lng': 74.4210,
        'speed_kmh': 64.0,
        'heading_deg': 40.0,
        'fuel_level': 77.0,
        'battery_soc': 93.0,
        'cargo_temp_c': 23.0,
        'target_temp_c': 20.0,
        'status': 'IN_TRANSIT',
        'assigned_route_id': 'RT-212',
        'route_completion_pct': 60.0,
        'has_active_dtc': 0,
        'tire_pressure_fl': 34.2,
        'tire_pressure_fr': 34.2,
        'tire_pressure_rl': 35.6,
        'tire_pressure_rr': 35.4,
      },
    ];

    for (final v in initialVehicles) {
      await db.insert('vehicles', v);
    }

    // Initial Primary Route (RT-201)
    await db.insert('routes', {
      'id': 'RT-201',
      'name': 'Lahore Freight Trunk Corridor Alpha',
      'vehicle_id': 'VH-101',
      'origin_name': 'Thokar Logistics Depot',
      'origin_lat': 31.4700,
      'origin_lng': 74.2720,
      'destination_name': 'Sundar Freight Terminal',
      'destination_lat': 31.2820,
      'destination_lng': 74.1750,
      'total_distance_km': 48.6,
      'optimized_distance_km': 39.2,
      'fuel_saved_liters': 3.8,
      'minutes_saved': 24,
      'is_optimized': 1,
      'status': 'ACTIVE',
    });

    // Initial Waybill Stops for RT-201
    final initialStops = [
      {
        'id': 'WB-7001',
        'route_id': 'RT-201',
        'sequence_order': 1,
        'stop_name': 'Multan Road Logistics Depot',
        'latitude': 31.4700,
        'longitude': 74.2720,
        'cargo_description': 'High-Density Pallet Freight',
        'weight_kg': 4200.0,
        'priority': 'SCHEDULED_FREIGHT',
        'status': 'DELIVERED',
        'recipient_name': 'Asim Jamil (Depot Supv)',
        'recipient_signature_svg': 'M 10 50 Q 50 10 90 50 T 170 50',
        'delivered_at': '2026-11-14 14:30:00',
        'exception_reason': null,
      },
      {
        'id': 'WB-7002',
        'route_id': 'RT-201',
        'sequence_order': 2,
        'stop_name': 'Gulberg Commercial Distribution Hub',
        'latitude': 31.5150,
        'longitude': 74.3450,
        'cargo_description': 'Insulated Biologics & Vaccines',
        'weight_kg': 650.0,
        'priority': 'URGENT_COLD_CHAIN',
        'status': 'OUT_FOR_DELIVERY',
        'recipient_name': null,
        'recipient_signature_svg': null,
        'delivered_at': null,
        'exception_reason': null,
      },
      {
        'id': 'WB-7003',
        'route_id': 'RT-201',
        'sequence_order': 3,
        'stop_name': 'Kot Lakhpat Industrial Park',
        'latitude': 31.4420,
        'longitude': 74.3310,
        'cargo_description': 'Precision Electronic Components',
        'weight_kg': 1200.0,
        'priority': 'STANDARD_PARCEL',
        'status': 'PENDING',
        'recipient_name': null,
        'recipient_signature_svg': null,
        'delivered_at': null,
        'exception_reason': null,
      },
      {
        'id': 'WB-7004',
        'route_id': 'RT-201',
        'sequence_order': 4,
        'stop_name': 'Sundar Industrial Estate Terminal',
        'latitude': 31.2820,
        'longitude': 74.1750,
        'cargo_description': 'Industrial Machinery Spares',
        'weight_kg': 3100.0,
        'priority': 'SCHEDULED_FREIGHT',
        'status': 'PENDING',
        'recipient_name': null,
        'recipient_signature_svg': null,
        'delivered_at': null,
        'exception_reason': null,
      },
      {
        'id': 'WB-7005',
        'route_id': 'RT-201',
        'sequence_order': 5,
        'stop_name': 'Raiwind Regional Distribution Center',
        'latitude': 31.2480,
        'longitude': 74.2150,
        'cargo_description': 'Cold-Chain Dairy Consignments',
        'weight_kg': 1850.0,
        'priority': 'URGENT_COLD_CHAIN',
        'status': 'EXCEPTION',
        'recipient_name': null,
        'recipient_signature_svg': null,
        'delivered_at': null,
        'exception_reason': 'Geofence Traffic Bottleneck on Canal Expressway',
      },
    ];

    for (final s in initialStops) {
      await db.insert('waybill_stops', s);
    }

    // Initial DTC Faults
    final initialDtc = [
      {
        'id': 'DTC-01',
        'vehicle_id': 'VH-102',
        'code': 'P0128',
        'title': 'Coolant Thermostat Below Regulating Temp',
        'severity': 'WARNING',
        'system': 'Powertrain Engine Cooling',
        'status': 'ACTIVE',
        'logged_at': '2026-11-14 11:20:15',
      },
      {
        'id': 'DTC-02',
        'vehicle_id': 'VH-102',
        'code': 'C0034',
        'title': 'Right Front Wheel Speed Sensor Range Performance',
        'severity': 'WARNING',
        'system': 'Chassis Anti-Lock Braking',
        'status': 'ACTIVE',
        'logged_at': '2026-11-14 11:22:40',
      },
      {
        'id': 'DTC-03',
        'vehicle_id': 'VH-105',
        'code': 'P0534',
        'title': 'Air Conditioner Refrigerant Charge Loss / Reefer Excursion',
        'severity': 'CRITICAL',
        'system': 'Auxiliary Cold-Chain Reefer',
        'status': 'ACTIVE',
        'logged_at': '2026-11-14 12:45:10',
      },
      {
        'id': 'DTC-04',
        'vehicle_id': 'VH-101',
        'code': 'P0420',
        'title': 'Catalyst System Efficiency Below Threshold',
        'severity': 'INFO',
        'system': 'Exhaust Emission Control',
        'status': 'CLEARED',
        'logged_at': '2026-11-13 18:00:00',
      },
    ];

    for (final d in initialDtc) {
      await db.insert('dtc_faults', d);
    }

    // Initial AI Assistant conversation logs
    await db.insert('ai_dispatch_logs', {
      'id': 'MSG-001',
      'role': 'assistant',
      'content': 'FleetRoute On-Device AI Dispatch Copilot initialized. All 12 fleet telematics streams, cold-chain monitors, and OBD-II CAN-bus interfaces are online. How can I assist dispatch operations today?',
      'timestamp': '2026-11-14 14:00:00',
    });

    await _seedHosData(db);
  }

  Future<void> _seedHosData(Database db) async {
    final hosCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM driver_hos_records'),
    );
    if (hosCount == null || hosCount == 0) {
      final initialHosRecords = [
        {
          'driver_id': 'DRV-101',
          'driver_name': 'Tariq Mehmood',
          'vehicle_id': 'VH-101',
          'current_status': 'DRIVING',
          'driving_seconds': 24300, // 6h 45m
          'on_duty_seconds': 27000, // 7h 30m
          'seconds_until_break': 4500, // 1h 15m remaining
          'break_duration_seconds': 0,
          'last_status_change': '2026-11-16 06:00:00',
        },
        {
          'driver_id': 'DRV-102',
          'driver_name': 'Rashid Qureshi',
          'vehicle_id': 'VH-102',
          'current_status': 'DRIVING',
          'driving_seconds': 36900, // 10h 15m
          'on_duty_seconds': 41400, // 11h 30m
          'seconds_until_break': 1800, // 30m remaining
          'break_duration_seconds': 0,
          'last_status_change': '2026-11-16 04:30:00',
        },
        {
          'driver_id': 'DRV-103',
          'driver_name': 'Zahid Bilal',
          'vehicle_id': 'VH-103',
          'current_status': 'ON_DUTY',
          'driving_seconds': 12000, // 3h 20m
          'on_duty_seconds': 18000, // 5h 00m
          'seconds_until_break': 16800, // 4h 40m remaining
          'break_duration_seconds': 0,
          'last_status_change': '2026-11-16 08:00:00',
        },
      ];

      for (final rec in initialHosRecords) {
        await db.insert(
          'driver_hos_records',
          rec,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    }

    final restStopsCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM rest_stops'),
    );
    if (restStopsCount == null || restStopsCount == 0) {
      final initialRestStops = [
        {
          'id': 'RS-001',
          'name': 'M-2 Sukheke Service Area & Freight Rest Plaza',
          'highway': 'M-2 Motorway Km 87',
          'latitude': 31.8670,
          'longitude': 73.5120,
          'amenities': 'Diesel High-Flow,Secure Truck Parking,Driver Showers,Diner,Weigh Station',
          'available_truck_bays': 34,
        },
        {
          'id': 'RS-002',
          'name': 'M-2 Sial Rest Area & Heavy Vehicle Terminal',
          'highway': 'M-2 Motorway Km 132',
          'latitude': 32.1480,
          'longitude': 73.1250,
          'amenities': 'Diesel High-Flow,Truck Tire Repair,Mosque,Rest Cabins,24/7 Canteen',
          'available_truck_bays': 28,
        },
        {
          'id': 'RS-003',
          'name': 'N-5 Gujranwala Freight Logistics Oasis',
          'highway': 'Grand Trunk Road (N-5) Km 65',
          'latitude': 32.1877,
          'longitude': 74.1945,
          'amenities':
              'OBD Diagnostics Bay,High-Flow Diesel,Driver Lounge,Truck Wash',
          'available_truck_bays': 19,
        },
        {
          'id': 'RS-004',
          'name': 'Lahore Ring Road Southern Bypass Freight Oasis',
          'highway': 'L-20 Ring Road Km 24',
          'latitude': 31.4120,
          'longitude': 74.2250,
          'amenities': 'Reefer Plug-in Bays,Cold-Chain Inspection,Weigh-in-Motion,Security Patrol',
          'available_truck_bays': 42,
        },
        {
          'id': 'RS-005',
          'name': 'M-3 Abdul Hakeem Logistics Terminal',
          'highway': 'M-3 Motorway Km 45',
          'latitude': 31.5540,
          'longitude': 73.7210,
          'amenities': 'Diesel High-Flow,EV Megawatt Charging,Driver Showers,24/7 Cafeteria',
          'available_truck_bays': 25,
        },
      ];

      for (final rs in initialRestStops) {
        await db.insert(
          'rest_stops',
          rs,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    }
  }

  Future<void> close() async {
    final db = _database;
    if (db != null) {
      await db.close();
      _database = null;
    }
  }
}
