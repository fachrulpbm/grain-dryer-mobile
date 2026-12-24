import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart' hide Config;
import 'package:iconify_flutter/iconify_flutter.dart';
import 'package:iconify_flutter/icons/material_symbols.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pusher_client_fixed/pusher_client_fixed.dart';
import '../services/api_service.dart';
import '../config.dart'; 
import 'package:restart_app/restart_app.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  // StreamBuilder
  final StreamController<Map<String, dynamic>> _statusStreamController =
      StreamController<Map<String, dynamic>>.broadcast();

  // Data
  List<Map<String, dynamic>> moistureData = [];
  List<Map<String, dynamic>> grainTemperatureData = [];
  List<Map<String, dynamic>> roomTemperatureData = [];
  List<Map<String, dynamic>> burningTemperatureData = [];
  double? currentMoisture;
  String? estimatedDuration;
  String? estimatedFinish;
  bool isMoistureWarning = false;

  bool isLoading = true;
  bool hasOngoingProcess = true;
  String? globalError;

  List<Map<String, dynamic>> dryers = [];
  int? selectedDryerId;
  List<Map<String, dynamic>> selectedDryerDevices = [];
  String? selectedDryerName;
  String? selectedWarehouseName;

  bool _showAllDevices = false;

  // Pusher
  PusherClient? _pusher;
  Channel? _channel;

  static const _prefsKeySelectedDryer = 'selected_dryer_id';
  static const _prefsKeySelectedDryerName = 'selected_dryer_name';
  static const _prefsKeySelectedWarehouse = 'selected_dryer_warehouse';

  @override
  void initState() {
    super.initState();
    _bootstrap();

    _statusStreamController.stream.listen((payload) {
      setState(() {
        currentMoisture = payload['current_moisture'] != null
            ? double.tryParse(payload['current_moisture'].toString())
            : currentMoisture;

        estimatedDuration = payload['estimated_duration'] ??
            estimatedDuration ??
            'Belum dimulai';

        estimatedFinish =
            payload['estimated_finish'] ?? estimatedFinish ?? 'Belum dimulai';

        isMoistureWarning =
            (payload['is_moisture_warning'] ?? isMoistureWarning) == true;
      });
    });
  }

  Future<void> _bootstrap() async {
    final prefs = await SharedPreferences.getInstance();
    final savedId = prefs.getInt(_prefsKeySelectedDryer);
    if (savedId != null) selectedDryerId = savedId;
    selectedDryerName = prefs.getString(_prefsKeySelectedDryerName);
    selectedWarehouseName = prefs.getString(_prefsKeySelectedWarehouse);

    await fetchUserDryers();
    if (selectedDryerId != null) {
      await fetchDashboardData(); // initial snapshot
      await _initPusher(selectedDryerId!); // realtime stream
    }
  }

  @override
  void dispose() {
    _disconnectPusher();
    _statusStreamController.close();
    super.dispose();
  }

  /// Init koneksi Pusher
  Future<void> _initPusher(int dryerId) async {
    final token = await ApiService.getToken();

    _pusher = PusherClient(
      "app-key-12345",
      PusherOptions(
        host: "10.0.141.185",
        wsPort: 6001,
        wssPort: 6001,
        encrypted: false,
        auth: PusherAuth(
          "${Config.baseUrl}/api/broadcasting/auth",
          headers: {
            "Authorization": "Bearer $token",
            'Accept': 'application/json',
          },
        ),
      ),
      autoConnect: false,
      enableLogging: true,
    );

    _pusher?.connect();

    _channel = _pusher?.subscribe("private-dryer.$dryerId");
    _channel?.bind("dashboard.updated", (event) async {
      if (event?.data == null) return;

      final decoded = jsonDecode(event!.data!);

      final int eventDryerId = decoded['dryerId'] ?? -1;
      final payload = decoded['payload'];

      final prefs = await SharedPreferences.getInstance();
      final selectedId = prefs.getInt(_prefsKeySelectedDryer);

      if (selectedId == null || eventDryerId != selectedId) {
        return;
      }

      if (payload == null) {
        return;
      }

      // print("📡 Event diterima untuk dryer $eventDryerId: $payload");
      _statusStreamController.add(payload);
    });
  }

  void _disconnectPusher() {
    try {
      if (_channel != null) {
        _pusher?.unsubscribe(_channel!.name); // pakai client, bukan channel
        _channel = null;
      }
      _pusher?.disconnect();
    } catch (e) {
      print("Error disconnecting pusher: $e");
    }
  }

  /// Ambil daftar bed dryer milik user yang login (sekaligus sensor devices & lokasi dari warehouse)
  Future<void> fetchUserDryers() async {
    setState(() {
      isLoading = true;
      globalError = null;
    });

    try {
      final res = await ApiService.authorizedGet('/api/mybed-dryers');
      if (res.statusCode == 401) {
        await ApiService.clearToken();
        if (!mounted) return;
        Navigator.of(context).pushNamedAndRemoveUntil('/login', (r) => false);
        return;
      }
      if (res.statusCode != 200) {
        throw Exception('Gagal memuat daftar bed dryer');
      }

      final list = jsonDecode(res.body);
      final parsed = (list as List).map<Map<String, dynamic>>((e) {
        final devices = (e['sensor_devices'] as List? ?? [])
            .map<Map<String, dynamic>>((d) => {
                  'device_id': d['device_id'],
                  'device_name': d['device_name'],
                  'address': d['address'],
                  'location': d['location'],
                  'status': d['status'] == true,
                })
            .toList();

        return {
          'dryer_id': e['dryer_id'],
          'nama': e['nama'] ?? 'Bed Dryer',
          'lokasi': e['lokasi'], // dari warehouses.nama
          'devices': devices,
        };
      }).toList();

      setState(() {
        dryers = parsed;

        if (dryers.isNotEmpty) {
          // jika ada yang tersimpan dan masih ada di list -> pakai
          if (selectedDryerId != null &&
              dryers.any((d) => d['dryer_id'] == selectedDryerId)) {
            final d =
                dryers.firstWhere((x) => x['dryer_id'] == selectedDryerId);
            selectedDryerDevices =
                List<Map<String, dynamic>>.from(d['devices'] ?? []);
          } else {
            // fallback ke pertama
            selectedDryerId = dryers.first['dryer_id'] as int;
            selectedDryerDevices =
                List<Map<String, dynamic>>.from(dryers.first['devices'] ?? []);

            selectedDryerName = dryers.first['nama']?.toString();
            selectedWarehouseName = dryers.first['lokasi']?.toString();

            _saveSelectedDryerSelection(
              id: selectedDryerId,
              name: selectedDryerName,
              warehouse: selectedWarehouseName,
            );
          }

          // reset expand saat ganti pilihan / pertama kali load
          _showAllDevices = false;

          fetchDashboardData();
        } else {
          // Tidak ada dryer milik user
          isLoading = false;
          hasOngoingProcess = false;
          currentMoisture = null;
          estimatedDuration = 'Belum dimulai';
          estimatedFinish = 'Belum dimulai';
          isMoistureWarning = false;
          moistureData = [];
          grainTemperatureData = [];
          roomTemperatureData = [];
          burningTemperatureData = [];
          selectedDryerDevices = [];
          selectedDryerId = null;
          selectedDryerName = null;
          selectedWarehouseName = null;
          _saveSelectedDryerSelection(id: null);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        globalError = 'Gagal memuat bed dryer: $e';
        isLoading = false;
      });
    }
  }

  Future<void> _saveSelectedDryerSelection({
    int? id,
    String? name,
    String? warehouse,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (id == null) {
      await prefs.remove(_prefsKeySelectedDryer);
      await prefs.remove(_prefsKeySelectedDryerName);
      await prefs.remove(_prefsKeySelectedWarehouse);
    } else {
      await prefs.setInt(_prefsKeySelectedDryer, id);
      await prefs.setString(_prefsKeySelectedDryerName, name ?? '');
      await prefs.setString(_prefsKeySelectedWarehouse, warehouse ?? '');
    }
  }

  /// Ambil dashboard-data untuk dryer_id terpilih
  Future<void> fetchDashboardData() async {
    final dryerId = selectedDryerId;
    if (dryerId == null) return;

    try {
      final res = await ApiService.authorizedGet(
        '/api/dashboard-data',
        params: {'dryer_id': dryerId.toString()},
      );

      if (res.statusCode == 401) {
        await ApiService.clearToken();
        if (!mounted) return;
        Navigator.of(context).pushNamedAndRemoveUntil('/login', (r) => false);
        return;
      }

      if (res.statusCode != 200) {
        throw Exception('Failed to load dashboard data');
      }

      final data = jsonDecode(res.body);

      setState(() {
        final md = (data['moisture_data'] as List?) ?? const [];
        final gd = (data['grain_temperature_data'] as List?) ?? const [];
        final rd = (data['room_temperature_data'] as List?) ?? const [];
        final bd = (data['burning_temperature_data'] as List?) ?? const [];

        final isEmptyAll = data['current_moisture'] == null &&
            data['estimated_duration'] == null &&
            data['estimated_finish'] == null &&
            md.isEmpty &&
            gd.isEmpty &&
            rd.isEmpty &&
            bd.isEmpty;

        if (isEmptyAll) {
          hasOngoingProcess = false;
          currentMoisture = null;
          estimatedDuration = 'Belum dimulai';
          estimatedFinish = 'Belum dimulai';
          isMoistureWarning = false;
          moistureData = [];
          grainTemperatureData = [];
          roomTemperatureData = [];
          burningTemperatureData = [];
        } else {
          hasOngoingProcess = true;
          currentMoisture = data['current_moisture'] != null
              ? double.tryParse(data['current_moisture'].toString())
              : null;
          estimatedDuration = data['estimated_duration'] ?? 'Belum dimulai';
          estimatedFinish = data['estimated_finish'] ?? 'Belum dimulai';
          isMoistureWarning = (data['is_moisture_warning'] ?? false) == true;

          moistureData = List<Map<String, dynamic>>.from(md).map((item) {
            final v = item['data'];
            return {
              'time': item['time'],
              'data': v == null ? null : double.tryParse(v.toString()),
            };
          }).toList();

          grainTemperatureData =
              List<Map<String, dynamic>>.from(gd).map((item) {
            final v = item['data'];
            return {
              'time': item['time'],
              'data': v == null ? null : double.tryParse(v.toString()),
            };
          }).toList();

          roomTemperatureData = List<Map<String, dynamic>>.from(rd).map((item) {
            final v = item['data'];
            return {
              'time': item['time'],
              'data': v == null ? null : double.tryParse(v.toString()),
            };
          }).toList();

          burningTemperatureData =
              List<Map<String, dynamic>>.from(bd).map((item) {
            final v = item['data'];
            return {
              'time': item['time'],
              'data': v == null ? null : double.tryParse(v.toString()),
            };
          }).toList();
        }

        isLoading = false;
        globalError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        isLoading = false;
        hasOngoingProcess = false;
        currentMoisture = null;
        estimatedDuration = 'Belum dimulai';
        estimatedFinish = 'Belum dimulai';
        isMoistureWarning = false;
        moistureData = [];
        grainTemperatureData = [];
        roomTemperatureData = [];
        burningTemperatureData = [];
        globalError = 'Gagal memuat data: $e';
      });
    }
  }

  // Future<void> _doLogout() async {
  //   await ApiService.logout();
  //   if (!mounted) return;
  //   Navigator.of(context).pushNamedAndRemoveUntil('/login', (r) => false);
  // }

  void _performLogout() async {
    await ApiService.clearToken();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (r) => false);
  }

  void _showLogoutConfirmationModal() {
    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return WillPopScope(
          onWillPop: () async => false,
          child: Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(30),
            ),
            child: Container(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Iconify(
                    MaterialSymbols.warning_rounded,
                    size: 60,
                    color: Colors.orange,
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Konfirmasi Logout',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E3A8A),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Apakah Anda yakin ingin logout dari akun ini?',
                    style: TextStyle(
                      fontSize: 16,
                      color: Color(0xFF333333),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      ElevatedButton(
                        onPressed: () {
                          if (Navigator.canPop(context)) {
                            Navigator.of(context).pop();
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1E3A8A),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        child: const Text(
                          'Batal',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                      ElevatedButton(
                        onPressed: () {
                          if (Navigator.canPop(context)) {
                            Navigator.of(context).pop();
                          }
                          _performLogout();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        child: const Text(
                          'Yakin',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _currentDryerName() {
    final idx = dryers.indexWhere((d) => d['dryer_id'] == selectedDryerId);
    if (idx == -1) return 'Tidak ada';
    final nama = dryers[idx]['nama']?.toString() ?? 'Bed Dryer';
    final lokasi = dryers[idx]['lokasi']?.toString();
    return (lokasi == null || lokasi.isEmpty) ? nama : '$nama · $lokasi';
  }

  void _showDryerPickerBottomSheet() {
    if (dryers.isEmpty) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Pilih Bed Dryer',
                  style: GoogleFonts.montserrat(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1E3A8A),
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: dryers.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final d = dryers[i];
                      final id = d['dryer_id'] as int;
                      final isSelected = id == selectedDryerId;
                      return ListTile(
                        dense: true,
                        title: Text(
                          d['nama']?.toString() ?? 'Bed Dryer',
                          style: GoogleFonts.montserrat(
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w600,
                            color: const Color(0xFF1E3A8A),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: (d['lokasi'] != null &&
                                d['lokasi'].toString().isNotEmpty)
                            ? Text(
                                d['lokasi'].toString(),
                                style: GoogleFonts.montserrat(
                                  fontSize: 12,
                                  color: const Color(0xFF333333),
                                ),
                                overflow: TextOverflow.ellipsis,
                              )
                            : null,
                        trailing: isSelected
                            ? const Iconify(
                                MaterialSymbols.check_circle_rounded,
                                color: Color(0xFF1E3A8A),
                                size: 22,
                              )
                            : null,
                        onTap: () async {
                          setState(() {
                            selectedDryerId = id;
                            selectedDryerDevices =
                                List<Map<String, dynamic>>.from(
                                    d['devices'] ?? []);
                            selectedDryerName = d['nama']?.toString();
                            selectedWarehouseName = d['lokasi']?.toString();
                            isLoading = true;
                            _showAllDevices = false; // reset expand
                          });
                          await _saveSelectedDryerSelection(
                            id: id,
                            name: selectedDryerName,
                            warehouse: selectedWarehouseName,
                          );
                          Navigator.of(context).pop();
                          Restart.restartApp();
                          // await fetchDashboardData(); // sekali untuk isi awal
                          // await _initPusher(selectedDryerId!);
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      'Tutup',
                      style: GoogleFonts.montserrat(
                        color: const Color(0xFF1E3A8A),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  double getMinY(List<Map<String, dynamic>> data, {bool isBurning = false}) {
    final vals = data
        .map((e) => e['data'])
        .where((v) => v != null)
        .map((v) => v as double)
        .toList();
    if (vals.isEmpty) return isBurning ? 250.0 : 10.0;
    final minData = vals.reduce((a, b) => a < b ? a : b);
    return minData - (isBurning ? 10 : 2);
  }

  double getMaxY(List<Map<String, dynamic>> data, {bool isBurning = false}) {
    final vals = data
        .map((e) => e['data'])
        .where((v) => v != null)
        .map((v) => v as double)
        .toList();
    if (vals.isEmpty) return isBurning ? 350.0 : 30.0;
    final maxData = vals.reduce((a, b) => a > b ? a : b);
    return maxData + (isBurning ? 10 : 2);
  }

  Future<void> _onRefresh() async {
    if (dryers.isEmpty) {
      await fetchUserDryers();
    } else {
      await fetchDashboardData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;
    final double paddingHorizontal = screenWidth * 0.05;
    double titleFontSize = 22;
    double cardTitleFontSize = 16;
    double cardSubFontSize = 14;

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFFFFFFFF),
            Color(0xFFE6F4EA),
            Color(0xFFE6F0FA),
            Color(0xFFFFFDE7),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: SafeArea(
        child: RefreshIndicator(
          onRefresh: _onRefresh,
          child: isLoading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    // HEADER
                    Padding(
                      padding: EdgeInsets.symmetric(
                          horizontal: paddingHorizontal, vertical: 20),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Dashboard',
                            style: GoogleFonts.montserrat(
                              fontSize: titleFontSize,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF1E3A8A),
                            ),
                          ),
                          InkWell(
                            onTap: _showLogoutConfirmationModal,
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.8),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color:
                                      const Color(0xFF1E3A8A).withOpacity(0.2),
                                  width: 1,
                                ),
                              ),
                              child: const Iconify(
                                MaterialSymbols.logout_rounded,
                                size: 24,
                                color: Color(0xFF1E3A8A),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (globalError != null) ...[
                      Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: paddingHorizontal),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.red.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(8),
                            border:
                                Border.all(color: Colors.red.withOpacity(0.2)),
                          ),
                          child: Text(
                            globalError!,
                            style: GoogleFonts.montserrat(
                              color: Colors.red.shade700,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    if (dryers.isEmpty) ...[
                      Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: paddingHorizontal),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.blueGrey.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Anda belum memiliki Bed Dryer terdaftar.',
                            style: GoogleFonts.montserrat(
                              color: const Color(0xFF1E3A8A),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ] else ...[
                      Expanded(
                        child: ListView(
                          padding: EdgeInsets.symmetric(
                              horizontal: paddingHorizontal),
                          children: [
                            // === PICKER CARD: Bed Dryer aktif ===
                            GestureDetector(
                              onTap: _showDryerPickerBottomSheet,
                              child: Container(
                                decoration: BoxDecoration(
                                  color:
                                      const Color(0xFF1E3A8A).withOpacity(0.05),
                                  borderRadius: BorderRadius.circular(15),
                                  border: Border.all(
                                    color: const Color(0xFF1E3A8A)
                                        .withOpacity(0.1),
                                    width: 1,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.03),
                                      blurRadius: 5,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                padding: const EdgeInsets.symmetric(
                                    vertical: 12, horizontal: 12),
                                child: Row(
                                  children: [
                                    const Iconify(
                                      MaterialSymbols.devices_rounded,
                                      size: 22,
                                      color: Color(0xFF1E3A8A),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Pantau Bed Dryer',
                                            style: GoogleFonts.montserrat(
                                              fontSize: 12,
                                              color: const Color(0xFF333333),
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            _currentDryerName(),
                                            style: GoogleFonts.montserrat(
                                              fontSize: 14,
                                              color: const Color(0xFF1E3A8A),
                                              fontWeight: FontWeight.w700,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const Iconify(
                                      MaterialSymbols.arrow_forward_ios_rounded,
                                      size: 22,
                                      color: Color(0xFF1E3A8A),
                                    ),
                                  ],
                                ),
                              ),
                            ).animate().fadeIn(duration: 350.ms).slideY(
                                begin: -0.04,
                                duration: 350.ms,
                                curve: Curves.easeOutCubic),

                            const SizedBox(height: 12),

                            // === DEVICES CARD: daftar perangkat terpasang (expand/collapse) ===
                            _DevicesCard(
                              devices: selectedDryerDevices,
                              isExpanded: _showAllDevices,
                              onToggle: () {
                                setState(() {
                                  _showAllDevices = !_showAllDevices;
                                });
                              },
                            )
                                .animate()
                                .fadeIn(duration: 350.ms, delay: 100.ms)
                                .slideY(
                                    begin: -0.03,
                                    duration: 350.ms,
                                    curve: Curves.easeOutCubic),

                            const SizedBox(height: 16),

                            // === Card Status Pengeringan Gabah ===
                            StreamBuilder<Map<String, dynamic>>(
                              stream: _statusStreamController.stream,
                              builder: (context, snapshot) {
                                final payload = snapshot.data;
                                if (payload != null) {
                                  currentMoisture =
                                      payload['current_moisture'] != null
                                          ? double.tryParse(
                                              payload['current_moisture']
                                                  .toString())
                                          : currentMoisture;
                                  estimatedDuration =
                                      payload['estimated_duration'] ??
                                          estimatedDuration ??
                                          'Belum dimulai';
                                  estimatedFinish =
                                      payload['estimated_finish'] ??
                                          estimatedFinish ??
                                          'Belum dimulai';
                                  isMoistureWarning =
                                      (payload['is_moisture_warning'] ??
                                              isMoistureWarning) ==
                                          true;
                                }

                                return DryingInfoCard(
                                  currentMoisture: currentMoisture ?? 0.0,
                                  estimatedDuration:
                                      estimatedDuration ?? 'Belum dimulai',
                                  estimatedFinish:
                                      estimatedFinish ?? 'Belum dimulai',
                                  isMoistureWarning: isMoistureWarning,
                                  cardTitleFontSize: cardTitleFontSize,
                                  cardSubFontSize: cardSubFontSize,
                                );
                              },
                            ),

                            if (!hasOngoingProcess) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.blue.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  children: [
                                    const Iconify(
                                      MaterialSymbols.info_rounded,
                                      size: 20,
                                      color: Color(0xFF1E3A8A),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Mulai pengeringan untuk melihat data real-time.',
                                        style: GoogleFonts.montserrat(
                                          fontSize: cardSubFontSize,
                                          color: const Color(0xFF1E3A8A),
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 20),

                            // === Grafik ===
                            // === Grafik Kadar Air ===
                            StreamBuilder<Map<String, dynamic>>(
                              stream: _statusStreamController.stream,
                              builder: (context, snapshot) {
                                final payload = snapshot.data;

                                if (payload != null) {
                                  moistureData =
                                      (payload['moisture_data'] as List? ?? [])
                                          .map<Map<String, dynamic>>((item) => {
                                                'time': item['time'],
                                                'data': item['data'] == null
                                                    ? null
                                                    : double.tryParse(
                                                        item['data']
                                                            .toString()),
                                              })
                                          .toList();
                                }

                                return DryingChart(
                                  title: 'Grafik Kadar Air',
                                  data: moistureData,
                                  unit: '%',
                                  color: const Color(0xFF1E3A8A),
                                  cardTitleFontSize: cardTitleFontSize,
                                  cardSubFontSize: cardSubFontSize,
                                  minY: getMinY(moistureData),
                                  maxY: getMaxY(moistureData),
                                  screenWidth: screenWidth,
                                );
                              },
                            ),

                            const SizedBox(height: 20),

                            // === Grafik Suhu Gabah ===
                            StreamBuilder<Map<String, dynamic>>(
                              stream: _statusStreamController.stream,
                              builder: (context, snapshot) {
                                final payload = snapshot.data;

                                if (payload != null) {
                                  grainTemperatureData = (payload[
                                                  'grain_temperature_data']
                                              as List? ??
                                          [])
                                      .map<Map<String, dynamic>>((item) => {
                                            'time': item['time'],
                                            'data': item['data'] == null
                                                ? null
                                                : double.tryParse(
                                                    item['data'].toString()),
                                          })
                                      .toList();
                                }

                                return DryingChart(
                                  title: 'Grafik Suhu Gabah',
                                  data: grainTemperatureData,
                                  unit: '°C',
                                  color: Colors.red,
                                  cardTitleFontSize: cardTitleFontSize,
                                  cardSubFontSize: cardSubFontSize,
                                  minY: getMinY(grainTemperatureData),
                                  maxY: getMaxY(grainTemperatureData),
                                  screenWidth: screenWidth,
                                );
                              },
                            ),

                            const SizedBox(height: 20),

// === Grafik Suhu Ruangan ===
                            StreamBuilder<Map<String, dynamic>>(
                              stream: _statusStreamController.stream,
                              builder: (context, snapshot) {
                                final payload = snapshot.data;

                                if (payload != null) {
                                  roomTemperatureData = (payload[
                                                  'room_temperature_data']
                                              as List? ??
                                          [])
                                      .map<Map<String, dynamic>>((item) => {
                                            'time': item['time'],
                                            'data': item['data'] == null
                                                ? null
                                                : double.tryParse(
                                                    item['data'].toString()),
                                          })
                                      .toList();
                                }

                                return DryingChart(
                                  title: 'Grafik Suhu Ruangan',
                                  data: roomTemperatureData,
                                  unit: '°C',
                                  color: Colors.green,
                                  cardTitleFontSize: cardTitleFontSize,
                                  cardSubFontSize: cardSubFontSize,
                                  minY: getMinY(roomTemperatureData),
                                  maxY: getMaxY(roomTemperatureData),
                                  screenWidth: screenWidth,
                                );
                              },
                            ),

                            const SizedBox(height: 20),

// === Grafik Suhu Pembakaran ===
                            StreamBuilder<Map<String, dynamic>>(
                              stream: _statusStreamController.stream,
                              builder: (context, snapshot) {
                                final payload = snapshot.data;

                                if (payload != null) {
                                  burningTemperatureData = (payload[
                                                  'burning_temperature_data']
                                              as List? ??
                                          [])
                                      .map<Map<String, dynamic>>((item) => {
                                            'time': item['time'],
                                            'data': item['data'] == null
                                                ? null
                                                : double.tryParse(
                                                    item['data'].toString()),
                                          })
                                      .toList();
                                }

                                return DryingChart(
                                  title: 'Grafik Suhu Pembakaran',
                                  data: burningTemperatureData,
                                  unit: '°C',
                                  color: Colors.orange,
                                  cardTitleFontSize: cardTitleFontSize,
                                  cardSubFontSize: cardSubFontSize,
                                  minY: getMinY(burningTemperatureData,
                                      isBurning: true),
                                  maxY: getMaxY(burningTemperatureData,
                                      isBurning: true),
                                  screenWidth: screenWidth,
                                );
                              },
                            ),

                            const SizedBox(height: 100),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

class _DevicesCard extends StatelessWidget {
  final List<Map<String, dynamic>> devices;
  final bool isExpanded;
  final VoidCallback onToggle;

  const _DevicesCard({
    super.key,
    required this.devices,
    required this.isExpanded,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final hasMoreThanTwo = devices.length > 2;
    final visibleDevices =
        isExpanded || !hasMoreThanTwo ? devices : devices.take(2).toList();

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1E3A8A).withOpacity(0.05),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: const Color(0xFF1E3A8A).withOpacity(0.1),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 5,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.all(12),
      child: devices.isEmpty
          ? Text(
              'Belum ada perangkat terpasang.',
              style: GoogleFonts.montserrat(
                color: const Color(0xFF1E3A8A),
                fontWeight: FontWeight.w600,
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header + tombol expand jika > 2 perangkat
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Perangkat',
                        style: GoogleFonts.montserrat(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          color: const Color(0xFF1E3A8A),
                        ),
                      ),
                    ),
                    if (hasMoreThanTwo)
                      InkWell(
                        onTap: onToggle,
                        borderRadius: BorderRadius.circular(20),
                        splashColor: const Color(0xFF1E3A8A).withOpacity(0.15),
                        highlightColor:
                            const Color(0xFF1E3A8A).withOpacity(0.08),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              vertical: 6, horizontal: 0),
                          child: Row(
                            children: [
                              Text(
                                isExpanded
                                    ? 'Sembunyikan'
                                    : 'Lihat semua (${devices.length})',
                                style: GoogleFonts.montserrat(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF1E3A8A),
                                ),
                              ),
                              const SizedBox(width: 6),
                              AnimatedRotation(
                                duration: const Duration(milliseconds: 200),
                                turns: isExpanded ? 0.5 : 0,
                                child: const Iconify(
                                  MaterialSymbols.expand_more_rounded,
                                  size: 20,
                                  color: Color(0xFF1E3A8A),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),

                // Daftar perangkat (dibatasi/semua sesuai expand)
                AnimatedSize(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeInOut,
                  child: Column(
                    children: visibleDevices.map((d) {
                      final bool active = d['status'] == true;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: const Color(0xFF1E3A8A).withOpacity(0.12),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Iconify(
                              MaterialSymbols.sensors_rounded,
                              size: 22,
                              color: Color(0xFF1E3A8A),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    d['device_name']?.toString() ?? 'Sensor',
                                    style: GoogleFonts.montserrat(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF1E3A8A),
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  if (d['location'] != null &&
                                      d['location'].toString().isNotEmpty)
                                    Text(
                                      d['location'].toString(),
                                      style: GoogleFonts.montserrat(
                                        fontSize: 12,
                                        color: const Color(0xFF333333),
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  vertical: 4, horizontal: 10),
                              decoration: BoxDecoration(
                                color: active
                                    ? Colors.green.shade100
                                    : Colors.red.shade100,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: active
                                      ? Colors.green.shade300
                                      : Colors.red.shade300,
                                ),
                              ),
                              child: Text(
                                active ? 'Aktif' : 'Nonaktif',
                                style: GoogleFonts.montserrat(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: active
                                      ? Colors.green.shade700
                                      : Colors.red.shade700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),

                // Jika collapsed dan ada sisa perangkat, tampilkan hint kecil
                if (!isExpanded && hasMoreThanTwo)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '+ ${devices.length - 2} perangkat lainnya',
                      style: GoogleFonts.montserrat(
                        fontSize: 11.5,
                        color: const Color(0xFF1E3A8A),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class DryingInfoCard extends StatelessWidget {
  final double currentMoisture;
  final String estimatedDuration;
  final String estimatedFinish;
  final bool isMoistureWarning;
  final double cardTitleFontSize;
  final double cardSubFontSize;

  const DryingInfoCard({
    super.key,
    required this.currentMoisture,
    required this.estimatedDuration,
    required this.estimatedFinish,
    required this.isMoistureWarning,
    required this.cardTitleFontSize,
    required this.cardSubFontSize,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF1E3A8A).withOpacity(0.05),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
              color: const Color(0xFF1E3A8A).withOpacity(0.1), width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 5,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Iconify(
                    MaterialSymbols.spa_rounded,
                    size: 20,
                    color: Color(0xFF1E3A8A),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Status Pengeringan Gabah',
                    style: GoogleFonts.montserrat(
                      fontWeight: FontWeight.w700,
                      fontSize: cardTitleFontSize,
                      color: const Color(0xFF1E3A8A),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildInfoRow(
                icon: MaterialSymbols.water_drop_outline_rounded,
                label: 'Kadar Air Saat Ini',
                value: currentMoisture == 0.0
                    ? 'Belum dimulai'
                    : '${currentMoisture.toStringAsFixed(1)}%',
                fontSize: cardSubFontSize,
                textColor:
                    isMoistureWarning ? Colors.red : const Color(0xFF1E3A8A),
              ),
              const SizedBox(height: 8),
              _buildInfoRow(
                icon: MaterialSymbols.timer_outline_rounded,
                label: 'Estimasi Durasi',
                value: estimatedDuration,
                fontSize: cardSubFontSize,
              ),
              const SizedBox(height: 8),
              _buildInfoRow(
                icon: MaterialSymbols.event_available_rounded,
                label: 'Estimasi Selesai',
                value: estimatedFinish,
                fontSize: cardSubFontSize,
              ),
              if (isMoistureWarning) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Iconify(
                        MaterialSymbols.warning_rounded,
                        size: 20,
                        color: Colors.red,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          currentMoisture < 14.0
                              ? 'Kadar air terlalu rendah! Hentikan pengeringan.'
                              : 'Kadar air terlalu tinggi! Periksa pengaturan.',
                          style: GoogleFonts.montserrat(
                            fontSize: cardSubFontSize,
                            color: Colors.red,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow({
    required String icon,
    required String label,
    required String value,
    required double fontSize,
    Color textColor = const Color(0xFF1E3A8A),
  }) {
    return Row(
      children: [
        Iconify(
          icon,
          size: fontSize * 1.2,
          color: const Color(0xFF333333).withOpacity(0.7),
        ),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: GoogleFonts.montserrat(
            fontSize: fontSize,
            color: const Color(0xFF333333),
            fontWeight: FontWeight.w500,
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: GoogleFonts.montserrat(
              fontSize: fontSize,
              color: textColor,
              fontWeight: FontWeight.w600,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class DryingChart extends StatelessWidget {
  final String title;
  final List<Map<String, dynamic>> data;
  final String unit;
  final Color color;
  final double cardTitleFontSize;
  final double cardSubFontSize;
  final double minY;
  final double maxY;
  final double screenWidth;

  const DryingChart({
    super.key,
    required this.title,
    required this.data,
    required this.unit,
    required this.color,
    required this.cardTitleFontSize,
    required this.cardSubFontSize,
    required this.minY,
    required this.maxY,
    required this.screenWidth,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        width: screenWidth,
        decoration: BoxDecoration(
          color: const Color(0xFF1E3A8A).withOpacity(0.05),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
              color: const Color(0xFF1E3A8A).withOpacity(0.1), width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 5,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.montserrat(
                  fontWeight: FontWeight.w700,
                  fontSize: cardTitleFontSize,
                  color: const Color(0xFF1E3A8A),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 200,
                child: data.isEmpty
                    ? const Center(
                        child: Text('Tidak ada data grafik tersedia'))
                    : LineChart(
                        key: ValueKey(data.hashCode),
                        LineChartData(
                          gridData: const FlGridData(show: true),
                          titlesData: FlTitlesData(
                            leftTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 40,
                                getTitlesWidget: (value, meta) {
                                  return Text(
                                    '${value.toInt()}$unit',
                                    style: GoogleFonts.montserrat(
                                      fontSize: 14 * 0.9,
                                      color: const Color(0xFF333333),
                                    ),
                                  );
                                },
                              ),
                            ),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 30,
                                getTitlesWidget: (value, meta) {
                                  final index =
                                      (data.length - 1 - value.toInt()).toInt();
                                  if (index >= 0 && index < data.length) {
                                    return Text(
                                      data[index]['time'] ?? '',
                                      style: GoogleFonts.montserrat(
                                        fontSize: 14 * 0.7,
                                        color: const Color(0xFF333333),
                                      ),
                                    );
                                  }
                                  return const Text('');
                                },
                              ),
                            ),
                            topTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false)),
                            rightTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false)),
                          ),
                          borderData: FlBorderData(
                            show: true,
                            border: Border.all(
                              color: const Color(0xFF1E3A8A).withOpacity(0.2),
                            ),
                          ),
                          minX: 0,
                          maxX: data.isEmpty ? 4 : data.length - 1.0,
                          minY: minY,
                          maxY: maxY,
                          lineBarsData: [
                            LineChartBarData(
                              spots: data
                                  .asMap()
                                  .entries
                                  .where((e) => e.value['data'] != null)
                                  .map((e) => FlSpot(
                                        e.key.toDouble(),
                                        (e.value['data'] as double),
                                      ))
                                  .toList(),
                              isCurved: true,
                              color: color,
                              dotData: const FlDotData(show: true),
                              belowBarData: BarAreaData(show: false),
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
