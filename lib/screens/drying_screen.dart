import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:http/http.dart' as http;
import 'package:iconify_flutter/iconify_flutter.dart';
import 'package:iconify_flutter/icons/material_symbols.dart';
import 'package:modal_bottom_sheet/modal_bottom_sheet.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pusher_client_fixed/pusher_client_fixed.dart';
import 'package:intl/intl.dart';
import '../config.dart';
import '../widgets/prediction_form.dart';
import '../widgets/sensor_info_card.dart';
import '../widgets/sensor_details_modal.dart';
import '../services/api_service.dart';

class SensorReading {
  final int deviceId;
  final String deviceName;
  final String? location;
  final String? deviceType;
  final double? grainMoisture;
  final double? grainTemperature;
  final double? roomTemperature;
  final double? burningTemperature;
  final bool? stirrerStatus;
  final DateTime timestamp;

  SensorReading({
    required this.deviceId,
    required this.deviceName,
    this.location,
    this.deviceType,
    this.grainMoisture,
    this.grainTemperature,
    this.roomTemperature,
    this.burningTemperature,
    this.stirrerStatus,
    required this.timestamp,
  });

  factory SensorReading.fromJson(Map<String, dynamic> json) {
    return SensorReading(
      deviceId: json['device_id'] is int
          ? json['device_id']
          : int.parse(json['device_id'].toString()),
      deviceName: json['device_name'] ?? 'Unknown Device',
      location: json['location'],
      deviceType: json['device_type'],
      grainMoisture: json['grain_moisture'] != null
          ? (json['grain_moisture'] is String
              ? double.tryParse(json['grain_moisture'])
              : (json['grain_moisture'] as num?)?.toDouble())
          : null,
      grainTemperature: json['grain_temperature'] != null
          ? (json['grain_temperature'] is String
              ? double.tryParse(json['grain_temperature'])
              : (json['grain_temperature'] as num?)?.toDouble())
          : null,
      roomTemperature: json['room_temperature'] != null
          ? (json['room_temperature'] is String
              ? double.tryParse(json['room_temperature'])
              : (json['room_temperature'] as num?)?.toDouble())
          : null,
      burningTemperature: json['burning_temperature'] != null
          ? (json['burning_temperature'] is String
              ? double.tryParse(json['burning_temperature'])
              : (json['burning_temperature'] as num?)?.toDouble())
          : null,
      stirrerStatus: json['stirrer_status'] != null
          ? json['stirrer_status'] as bool
          : null,
      timestamp: DateTime.parse(json['timestamp']),
    );
  }
}

class DryingScreen extends StatefulWidget {
  const DryingScreen({super.key});

  @override
  State<DryingScreen> createState() => _DryingScreenState();
}

class _DryingScreenState extends State<DryingScreen> {
  PusherClient? _pusher;
  Channel? _channel;
  final StreamController<Map<String, dynamic>> _realtimeStreamController =
      StreamController.broadcast();

  List<SensorReading> currentGrainSensorReadings = [];
  List<SensorReading> initialGrainSensorReadings = [];
  double aggregatedGrainTemp = 0.0;
  double aggregatedMoistureContent = 0.0;
  double aggregatedRoomTemp = 0.0;
  double burningTemp = 0.0;
  bool stirrerStatus = false;
  int estimatedTime = 0;
  int elapsedTime = 0;
  bool isDryingActive = false;
  int? currentProcessId;
  String? statusMessage;
  String? _errorMessage;
  bool _isStopping = false;
  bool _isFetching = false;
  DateTime? _startedAt;
  double initialMoisture = 0.0;
  double _targetMoisture = 14.0;
  int grainWeight = 0;
  String? grainTypeName;
  final PanelController _panelController = PanelController();
  bool _isGrainTypeNull = false;

  int? _selectedDryerId;
  static const _prefsKeySelectedDryer = 'selected_dryer_id';
  static const _prefsKeySelectedDryerName = 'selected_dryer_name';
  static const _prefsKeySelectedWarehouse = 'selected_dryer_warehouse';

  String? _selectedDryerName;
  String? _selectedWarehouseName;

  @override
  void initState() {
    super.initState();
    _bootstrap();

    _realtimeStreamController.stream.listen((payload) {
      final dryingProcess = payload['drying_process'];
      bool newIsDryingActive = dryingProcess != null;
      int? newProcessId = dryingProcess?['process_id'];
      double newInitialMoisture = dryingProcess?['kadar_air_awal'] != null
          ? (dryingProcess['kadar_air_awal'] is String
              ? double.tryParse(dryingProcess['kadar_air_awal']) ?? 0.0
              : (dryingProcess['kadar_air_awal'] as num?)?.toDouble() ?? 0.0)
          : 0.0;
      String newGrainTypeName = dryingProcess?['nama_jenis'] ?? '';
      int newEstimatedTime = dryingProcess?['durasi_rekomendasi'] ?? 0;
      int newElapsedTime = dryingProcess?['durasi_terlaksana'] ?? 0;
      int newGrainWeight = dryingProcess?['berat_gabah_awal'] != null
          ? (dryingProcess['berat_gabah_awal'] is String
              ? int.tryParse(dryingProcess['berat_gabah_awal']) ?? 0
              : (dryingProcess['berat_gabah_awal'] as num?)?.toInt() ?? 0)
          : 0;
      String? newStatus = dryingProcess?['status'];
      bool isGrainTypeNull = dryingProcess?['grain_type_id'] == null;

      List<SensorReading> fetchedGrainReadings = [];
      List<SensorReading> fetchedInitialGrainReadings = [];

      for (var item in (payload['now_sensors']['data'] as List? ?? [])) {
        fetchedGrainReadings.add(SensorReading.fromJson(item));
      }

      for (var item in (payload['initial_sensors']['data'] as List? ?? [])) {
        fetchedInitialGrainReadings.add(SensorReading.fromJson(item));
      }

      if (mounted) {
        setState(() {
          _errorMessage = null;
          isDryingActive = newIsDryingActive;
          currentProcessId = newProcessId;
          initialMoisture = newInitialMoisture;
          grainTypeName = newGrainTypeName;
          estimatedTime = newEstimatedTime;
          elapsedTime = newElapsedTime;
          grainWeight = newGrainWeight;
          initialGrainSensorReadings = fetchedInitialGrainReadings;
          currentGrainSensorReadings = fetchedGrainReadings;
          _isGrainTypeNull = isGrainTypeNull;

          if (newStatus == 'completed') {
            statusMessage = null;
            isDryingActive = false;
            stirrerStatus = false;
          } else if (newStatus == 'pending') {
            statusMessage = isGrainTypeNull
                ? 'Proses pengeringan sudah dimulai, tetapi belum ada estimasi durasi karena data awal belum diinput. Silakan lengkapi data!'
                : 'Menunggu prediksi data...';
          } else {
            statusMessage =
                isDryingActive ? 'Prediksi sedang berjalan ($newStatus)' : null;
          }

          aggregatedGrainTemp =
              payload['now_sensors']['averageGrainTemperature'] != null
                  ? (payload['now_sensors']['averageGrainTemperature'] is String
                      ? double.tryParse(
                              payload['now_sensors']['averageGrainTemperature']) ??
                          0.0
                      : (payload['now_sensors']['averageGrainTemperature']
                              as num?)?.toDouble() ??
                          0.0)
                  : 0.0;

          aggregatedMoistureContent =
              payload['now_sensors']['averageGrainMoisture'] != null
                  ? (payload['now_sensors']['averageGrainMoisture'] is String
                      ? double.tryParse(
                              payload['now_sensors']['averageGrainMoisture']) ??
                          0.0
                      : (payload['now_sensors']['averageGrainMoisture'] as num?)
                              ?.toDouble() ??
                          0.0)
                  : 0.0;

          aggregatedRoomTemp =
              payload['now_sensors']['averageRoomTemperature'] != null
                  ? (payload['now_sensors']['averageRoomTemperature'] is String
                      ? double.tryParse(payload['now_sensors']
                              ['averageRoomTemperature']) ??
                          0.0
                      : (payload['now_sensors']['averageRoomTemperature']
                              as num?)?.toDouble() ??
                          0.0)
                  : 0.0;

          for (var reading in fetchedGrainReadings) {
            if (reading.deviceName.contains('Pembakaran') &&
                reading.burningTemperature != null) {
              burningTemp = reading.burningTemperature!;
            }
            if (reading.stirrerStatus != null) {
              stirrerStatus = reading.stirrerStatus!;
            }
          }

          if (dryingProcess != null) {
            if (dryingProcess['started_at'] != null &&
                dryingProcess['started_at'].isNotEmpty) {
              _startedAt = DateTime.parse(dryingProcess['started_at'])
                  .add(const Duration(hours: 7));
            }
            _targetMoisture = dryingProcess['kadar_air_target'] != null
                ? (dryingProcess['kadar_air_target'] is String
                    ? double.tryParse(dryingProcess['kadar_air_target']) ?? 14.0
                    : (dryingProcess['kadar_air_target'] as num?)?.toDouble() ??
                        14.0)
                : 14.0;
          }

          if (!isDryingActive) {
            aggregatedGrainTemp = 0.0;
            aggregatedMoistureContent = 0.0;
            aggregatedRoomTemp = 0.0;
            burningTemp = 0.0;
            stirrerStatus = false;
            currentGrainSensorReadings = [];
            initialGrainSensorReadings = [];
            _startedAt = null;
            _isGrainTypeNull = false;
          }
        });
      }
    });
  }

  Future<void> _bootstrap() async {
    final prefs = await SharedPreferences.getInstance();
    _selectedDryerId = prefs.getInt(_prefsKeySelectedDryer);
    _selectedDryerName = prefs.getString(_prefsKeySelectedDryerName);
    _selectedWarehouseName = prefs.getString(_prefsKeySelectedWarehouse);

    if (_selectedDryerId != null) {
      await _fetchData(); // initial snapshot
      await _initPusher(_selectedDryerId!); // realtime stream
    }
  }

  @override
  void dispose() {
    _channel?.unbind("realtime.updated");
    _pusher?.disconnect();
    _realtimeStreamController.close();
    super.dispose();
  }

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
            "Accept": "application/json",
          },
        ),
      ),
      autoConnect: false,
      enableLogging: true,
    );

    _pusher?.connect();
    _channel = _pusher?.subscribe("private-dryer.$dryerId");

    _channel?.bind("realtime.updated", (event) async {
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

      _realtimeStreamController.add(payload);
    });
  }

  Future<void> _fetchData() async {
    if (!mounted || _isFetching) return;

    setState(() {
      _isFetching = true;
    });

    try {
      final dryerIdParam =
          _selectedDryerId != null ? '?dryer_id=$_selectedDryerId' : '';
      final uri = Uri.parse('${Config.baseUrl}/api/realtime-data$dryerIdParam');

      final response = await http.get(uri).timeout(const Duration(seconds: 8));

      if (response.statusCode == 200 && mounted) {
        final data = jsonDecode(response.body);
        _realtimeStreamController.add(data);
      } else if (mounted) {
        setState(() {
          _errorMessage = 'Gagal memuat data: Status ${response.statusCode}';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Gagal memuat data: $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isFetching = false;
        });
      }
    }
  }

  Future<void> _onRefresh() async {
    if (_isFetching || !mounted) return;

    final prefs = await SharedPreferences.getInstance();
    final newId = prefs.getInt(_prefsKeySelectedDryer);
    final newName = prefs.getString(_prefsKeySelectedDryerName);
    final newWarehouse = prefs.getString(_prefsKeySelectedWarehouse);

    if (newId != _selectedDryerId) {
      _channel?.unbind("realtime.updated");
      _pusher?.disconnect();
      setState(() {
        _selectedDryerId = newId;
        _selectedDryerName = newName;
        _selectedWarehouseName = newWarehouse;
        _errorMessage = null;
      });
      if (newId != null) {
        await _initPusher(newId);
      }
    }

    await _fetchData();
  }

  Future<void> _stopPrediction() async {
    if (currentProcessId == null || _isStopping || !mounted) return;

    setState(() {
      _isStopping = true;
      _errorMessage = null;
    });

    try {
      final token = await ApiService.getToken();
      final response = await http
          .post(
            Uri.parse('${Config.baseUrl}/api/prediction/stop'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'process_id': currentProcessId}),
          )
          .timeout(const Duration(seconds: 8));

      if (response.statusCode == 200 && mounted) {
        setState(() {
          isDryingActive = false;
          currentProcessId = null;
          estimatedTime = 0;
          aggregatedGrainTemp = 0.0;
          aggregatedMoistureContent = 0.0;
          aggregatedRoomTemp = 0.0;
          burningTemp = 0.0;
          stirrerStatus = false;
          currentGrainSensorReadings = [];
          initialGrainSensorReadings = [];
          statusMessage = 'Prediksi dihentikan';
          _startedAt = null;
          _isGrainTypeNull = false;
        });
        _showCompletionModal('stop', 'Pengeringan dihentikan',
            'Proses pengeringan telah dihentikan secara manual.');
      } else if (mounted) {
        setState(() {
          _errorMessage = jsonDecode(response.body)['error'] ??
              'Gagal menghentikan prediksi';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Gagal menghentikan prediksi: $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isStopping = false;
        });
      }
    }
  }

  Future<void> _showPredictionFormModal(BuildContext context) async {
    if (!mounted) return;

    await showMaterialModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      enableDrag: true,
      builder: (BuildContext modalContext) {
        return WillPopScope(
          onWillPop: () async {
            if (Navigator.canPop(modalContext)) {
              Navigator.pop(modalContext);
            }
            return true;
          },
          child: SingleChildScrollView(
            controller: ModalScrollController.of(modalContext),
            child: PredictionForm(
              onCancel: () {
                if (Navigator.canPop(modalContext)) {
                  Navigator.pop(modalContext);
                }
              },
              onPredict: (grainType, grainWeight, targetMoisture, processId) {
                if (mounted) {
                  setState(() {
                    isDryingActive = true;
                    currentProcessId = processId;
                    statusMessage = 'Prediksi sedang berjalan (pending)';
                    _targetMoisture = targetMoisture;
                    _isGrainTypeNull = false;
                  });
                  if (Navigator.canPop(modalContext)) {
                    Navigator.pop(modalContext);
                  }
                  _showCompletionModal('start', 'Prediksi Dimulai',
                      'Prediksi dimulai: $grainType, ${grainWeight}kg, Target $targetMoisture%');
                }
              },
            ),
          ),
        );
      },
    );
  }

  void _showCompletionModal(String type, String title, String message) {
    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return WillPopScope(
          onWillPop: () async => false,
          child: Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            child: Container(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 500),
                    transitionBuilder:
                        (Widget child, Animation<double> animation) {
                      return ScaleTransition(scale: animation, child: child);
                    },
                    child: type == 'success'
                        ? const Iconify(
                            MaterialSymbols.check_circle_outline_rounded,
                            key: ValueKey('success'),
                            size: 60,
                            color: Colors.green,
                          )
                        : type == 'stop'
                            ? const Iconify(
                                MaterialSymbols.cancel_outline_rounded,
                                key: ValueKey('stop'),
                                size: 60,
                                color: Colors.red,
                              )
                            : const Iconify(
                                MaterialSymbols.hourglass_empty_rounded,
                                key: ValueKey('start'),
                                size: 60,
                                color: Color(0xFF1E3A8A),
                              ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E3A8A),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    message,
                    style: const TextStyle(
                      fontSize: 16,
                      color: Color(0xFF333333),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () {
                      if (Navigator.canPop(context)) {
                        Navigator.of(context).pop();
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1E3A8A),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'OK',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showStopConfirmationModal() {
    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return WillPopScope(
          onWillPop: () async => false,
          child: Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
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
                    'Konfirmasi Pemberhentian',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E3A8A),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Apakah Anda yakin ingin menghentikan proses pengeringan secara manual?',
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
                          backgroundColor: Colors.grey,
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
                          _stopPrediction();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1E3A8A),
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

  Widget _buildDryingDetailsPanel(BuildContext context) {
    final double screenHeight = MediaQuery.of(context).size.height;
    final double navBarHeight = (screenHeight * 0.08).clamp(60.0, 85.0) + 8.0;

    Widget buildSectionHeader(String title) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1E3A8A),
              ),
            ),
            const Divider(thickness: 1, height: 10),
          ],
        ),
      );
    }

    Widget buildDetailRow(String label, String value) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              flex: 6,
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 15,
                  color: Color(0xFF333333),
                  fontWeight: FontWeight.w500,
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              flex: 4,
              child: Text(
                value,
                style: const TextStyle(
                  fontSize: 15,
                  color: Color(0xFF1E3A8A),
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          ],
        ),
      );
    }

    String formatDuration(int minutes) {
      if (minutes <= 0) return 'Data tidak tersedia';
      final hours = minutes ~/ 60;
      final remainingMinutes = minutes % 60;
      return hours > 0
          ? '$hours Jam${remainingMinutes > 0 ? ' $remainingMinutes Menit' : ''}'
          : '$remainingMinutes Menit';
    }

    String formatDateTime(DateTime? dateTime) {
      if (dateTime == null) return 'Data tidak tersedia';
      final dateTimeWIB = dateTime.toUtc().add(const Duration(hours: 0));
      final now = DateTime.now().toUtc().add(const Duration(hours: 0));
      final isSameDay = dateTimeWIB.day == now.day &&
          dateTimeWIB.month == now.month &&
          dateTimeWIB.year == now.year;

      if (isSameDay) {
        return DateFormat('HH:mm').format(dateTimeWIB);
      } else {
        return DateFormat('HH:mm, d MMMM').format(dateTimeWIB);
      }
    }

    return StreamBuilder<Map<String, dynamic>>(
      stream: _realtimeStreamController.stream,
      builder: (context, snapshot) {
        final estimatedFinishTime = _startedAt != null && estimatedTime > 0
            ? DateTime.now().toUtc().add(Duration(hours: 7, minutes: estimatedTime))
            : null;

        return SlidingUpPanel(
          controller: _panelController,
          minHeight: navBarHeight + 65,
          maxHeight: screenHeight * 0.7,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(30),
            topRight: Radius.circular(30),
          ),
          backdropEnabled: true,
          backdropOpacity: 0.3,
          backdropTapClosesPanel: true,
          panel: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
            ),
            child: Column(
              children: [
                GestureDetector(
                  onTap: () {
                    _panelController.isPanelOpen
                        ? _panelController.close()
                        : _panelController.open();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Column(
                      children: [
                        Container(
                          width: 40,
                          height: 5,
                          decoration: BoxDecoration(
                            color: Colors.grey[300],
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Iconify(
                              MaterialSymbols.hourglass_empty_rounded,
                              size: 20,
                              color: Color(0xFF1E3A8A),
                            ),
                            const SizedBox(width: 8),
                            Text.rich(
                              TextSpan(
                                text: 'Estimasi: ',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF1E3A8A),
                                ),
                                children: [
                                  TextSpan(
                                    text: formatDuration(estimatedTime),
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF1E3A8A),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        buildSectionHeader('Detail Pengeringan'),
                        buildDetailRow(
                          'Dimulai Pada',
                          _startedAt != null
                              ? DateFormat('HH:mm, d MMMM').format(_startedAt!)
                              : 'Belum dimulai',
                        ),
                        buildDetailRow(
                          'Durasi Terlaksana',
                          formatDuration(elapsedTime ?? 0),
                        ),
                        buildDetailRow(
                          'Estimasi Selesai',
                          formatDateTime(estimatedFinishTime),
                        ),
                        buildDetailRow(
                          'Jenis Gabah',
                          grainTypeName != null && grainTypeName!.isNotEmpty
                              ? grainTypeName!
                              : 'Data tidak tersedia',
                        ),
                        buildDetailRow(
                          'Berat Gabah Awal',
                          grainWeight > 0
                              ? '${NumberFormat('#,###', 'id_ID').format(grainWeight)} kg'
                              : 'Data tidak tersedia',
                        ),
                        buildDetailRow(
                          'Kadar Air Gabah Awal',
                          initialMoisture > 0
                              ? '${initialMoisture.toStringAsFixed(2)}%'
                              : 'Data tidak tersedia',
                        ),
                        buildDetailRow(
                          'Kadar Air Saat Ini',
                          aggregatedMoistureContent > 0
                              ? '${aggregatedMoistureContent.toStringAsFixed(2)}%'
                              : 'Data tidak tersedia',
                        ),
                        buildDetailRow(
                          'Target Kadar Air',
                          _targetMoisture > 0
                              ? '${_targetMoisture.toStringAsFixed(0)}%'
                              : 'Data tidak tersedia',
                        ),
                      ],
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

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;
    final double screenHeight = MediaQuery.of(context).size.height;
    final double navBarHeight = (screenHeight * 0.08).clamp(60.0, 85.0) + 8.0;
    final double paddingHorizontal = screenWidth * 0.05;

    double titleFontSize = 22;
    double statusFontSize = 18;
    double subFontSize = 14;
    double buttonFontSize = 14;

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
        child: Stack(
          children: [
            RefreshIndicator(
              onRefresh: _onRefresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.only(
                  top: 0,
                  left: paddingHorizontal,
                  right: paddingHorizontal,
                  bottom: navBarHeight +
                      (isDryingActive && !statusMessage!.contains('pending')
                          ? 60
                          : 0),
                ),
                children: [
                  // === HEADER ===
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Pengeringan',
                          style: TextStyle(
                            fontSize: titleFontSize,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF1E3A8A),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // === CARD STATUS PENGERINGAN ===
                  Container(
                    padding: EdgeInsets.all(subFontSize * 1.2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black12,
                          blurRadius: 10,
                          offset: Offset(0, 4),
                        ),
                      ],
                      color: const Color(0xFF1E3A8A),
                    ),
                    child: SingleChildScrollView(
                      physics: const NeverScrollableScrollPhysics(),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.of(context).size.height * 0.4,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Status Pengeringan',
                              style: TextStyle(
                                fontWeight: FontWeight.w400,
                                fontSize: subFontSize,
                                color: const Color.fromARGB(255, 219, 231, 255),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _selectedDryerName != null &&
                                      _selectedDryerName!.isNotEmpty
                                  ? _selectedDryerName!
                                  : 'Bed Dryer: -',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: subFontSize * 0.9,
                                color: Colors.white.withOpacity(0.95),
                              ),
                            ),
                            if (_selectedWarehouseName != null &&
                                _selectedWarehouseName!.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2.0),
                                child: Text(
                                  _selectedWarehouseName!,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w500,
                                    fontSize: subFontSize * 0.85,
                                    color: Colors.white.withOpacity(0.9),
                                  ),
                                ),
                              ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Text(
                                  isDryingActive ? 'Aktif' : 'Nonaktif',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: statusFontSize * 0.85,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.all(2),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(50),
                                  ),
                                  child: Iconify(
                                    isDryingActive
                                        ? MaterialSymbols
                                            .check_circle_outline_rounded
                                        : MaterialSymbols.cancel_outline_rounded,
                                    size: statusFontSize * 0.7,
                                    color: isDryingActive
                                        ? const Color(0xFF4D94FF)
                                        : const Color(0xFFFF4D4D),
                                  ),
                                ),
                              ],
                            ),
                            if (statusMessage != null) ...[
                              const SizedBox(height: 10),
                              Text(
                                statusMessage!,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                            const SizedBox(height: 15),
                            Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () => SensorDetailsModal.show(
                                  context: context,
                                  type: 'moistureContent',
                                  initialReadings: initialGrainSensorReadings,
                                  currentReadings: currentGrainSensorReadings,
                                  aggregatedMoistureContent:
                                      aggregatedMoistureContent,
                                  targetMoisture: _targetMoisture,
                                ),
                                splashColor: Colors.white.withOpacity(0.2),
                                highlightColor: Colors.white.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: EdgeInsets.all(subFontSize * 0.6),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    children: [
                                      const Iconify(
                                        MaterialSymbols
                                            .water_drop_outline_rounded,
                                        size: 20,
                                        color: Colors.white,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          'Kadar Air Gabah: ${aggregatedMoistureContent.toStringAsFixed(2)}%',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: subFontSize * 0.95,
                                            color: Colors.white,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                          maxLines: 1,
                                        ),
                                      ),
                                      const Iconify(
                                        MaterialSymbols.chevron_right_rounded,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            Center(
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: statusMessage != null &&
                                          statusMessage!.contains('ongoing') &&
                                          !_isStopping
                                      ? () => _showStopConfirmationModal()
                                      : (statusMessage != null &&
                                              statusMessage!.contains('pending') &&
                                              !_isGrainTypeNull)
                                          ? null
                                          : () =>
                                              _showPredictionFormModal(context),
                                  splashColor: Colors.white.withOpacity(0.4),
                                  highlightColor: Colors.white.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(12),
                                  child: Ink(
                                    decoration: BoxDecoration(
                                      color: (statusMessage != null &&
                                                  statusMessage!
                                                      .contains('pending') &&
                                                  !_isGrainTypeNull) ||
                                              (statusMessage != null &&
                                                  statusMessage!
                                                      .contains('ongoing') &&
                                                  _isStopping)
                                          ? Colors.grey
                                          : Colors.white.withOpacity(0.25),
                                      border: Border.all(
                                        color: Colors.white.withOpacity(0.8),
                                        width: 1.5,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Container(
                                        padding: EdgeInsets.symmetric(
                                          vertical: buttonFontSize * 0.3,
                                          horizontal: buttonFontSize * 1.2,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (_isStopping)
                                              const SizedBox(
                                                width: 16,
                                                height: 16,
                                                child: CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  valueColor:
                                                      AlwaysStoppedAnimation(
                                                          Colors.white),
                                                ),
                                              ),
                                            if (_isStopping)
                                              const SizedBox(width: 8),
                                            Text(
                                              statusMessage != null &&
                                                      statusMessage!
                                                          .contains('ongoing')
                                                  ? (_isStopping
                                                      ? 'Memproses...'
                                                      : 'STOP')
                                                  : (statusMessage != null &&
                                                          statusMessage!.contains(
                                                              'pending') &&
                                                          !_isGrainTypeNull)
                                                      ? 'MULAI'
                                                      : 'INPUT DATA AWAL',
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: buttonFontSize * 0.95,
                                                color: Colors.white,
                                                letterSpacing: 0.5,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ).animate().fadeIn(duration: 600.ms).slideY(
                        begin: 0.2,
                        end: 0,
                        duration: 500.ms,
                        curve: Curves.easeOutCubic),

                  const SizedBox(height: 20),

                  // === KARTU SENSOR ===
                  StreamBuilder<Map<String, dynamic>>(
                    stream: _realtimeStreamController.stream,
                    builder: (context, snapshot) {
                      double newAggregatedGrainTemp = aggregatedGrainTemp;
                      if (snapshot.hasData && snapshot.data != null) {
                        final data = snapshot.data!;
                        newAggregatedGrainTemp = data['now_sensors']
                                    ['averageGrainTemperature'] !=
                                null
                            ? (data['now_sensors']['averageGrainTemperature']
                                    is String
                                ? double.tryParse(data['now_sensors']
                                        ['averageGrainTemperature']) ??
                                    0.0
                                : (data['now_sensors']['averageGrainTemperature']
                                        as num?)?.toDouble() ??
                                    0.0)
                            : 0.0;
                      }

                      return SensorInfoCard(
                        icon: MaterialSymbols.thermostat,
                        title: 'Suhu Gabah',
                        value: newAggregatedGrainTemp > 0
                            ? '${newAggregatedGrainTemp.toStringAsFixed(2)}°C'
                            : 'Data tidak tersedia',
                        type: 'grainTemp',
                        delay: 100.ms,
                        onTap: () => SensorDetailsModal.show(
                          context: context,
                          type: 'grainTemp',
                          initialReadings: initialGrainSensorReadings,
                          currentReadings: currentGrainSensorReadings,
                          aggregatedGrainTemp: newAggregatedGrainTemp,
                        ),
                      );
                    },
                  ),
                  StreamBuilder<Map<String, dynamic>>(
                    stream: _realtimeStreamController.stream,
                    builder: (context, snapshot) {
                      double newAggregatedRoomTemp = aggregatedRoomTemp;
                      if (snapshot.hasData && snapshot.data != null) {
                        final data = snapshot.data!;
                        newAggregatedRoomTemp = data['now_sensors']
                                    ['averageRoomTemperature'] !=
                                null
                            ? (data['now_sensors']['averageRoomTemperature']
                                    is String
                                ? double.tryParse(data['now_sensors']
                                        ['averageRoomTemperature']) ??
                                    0.0
                                : (data['now_sensors']['averageRoomTemperature']
                                        as num?)?.toDouble() ??
                                    0.0)
                            : 0.0;
                      }

                      return SensorInfoCard(
                        icon: MaterialSymbols.ac_unit_rounded,
                        title: 'Suhu Ruangan',
                        value: newAggregatedRoomTemp > 0
                            ? '${newAggregatedRoomTemp.toStringAsFixed(2)}°C'
                            : 'Data tidak tersedia',
                        type: 'roomTemp',
                        delay: 200.ms,
                        onTap: () => SensorDetailsModal.show(
                          context: context,
                          type: 'roomTemp',
                          initialReadings: initialGrainSensorReadings,
                          currentReadings: currentGrainSensorReadings,
                          aggregatedRoomTemp: newAggregatedRoomTemp,
                        ),
                      );
                    },
                  ),
                  StreamBuilder<Map<String, dynamic>>(
                    stream: _realtimeStreamController.stream,
                    builder: (context, snapshot) {
                      double newBurningTemp = burningTemp;
                      if (snapshot.hasData && snapshot.data != null) {
                        final data = snapshot.data!;
                        for (var reading
                            in (data['now_sensors']['data'] as List? ?? [])) {
                          final sensorReading = SensorReading.fromJson(reading);
                          if (sensorReading.deviceName.contains('Pembakaran') &&
                              sensorReading.burningTemperature != null) {
                            newBurningTemp = sensorReading.burningTemperature!;
                          }
                        }
                      }

                      return SensorInfoCard(
                        icon: MaterialSymbols.local_fire_department_rounded,
                        title: 'Suhu Pembakaran',
                        value: newBurningTemp > 0
                            ? '${newBurningTemp.toStringAsFixed(2)}°C'
                            : 'Data tidak tersedia',
                        type: 'burningTemp',
                        delay: 300.ms,
                        onTap: () => SensorDetailsModal.show(
                          context: context,
                          type: 'burningTemp',
                          initialReadings: initialGrainSensorReadings,
                          currentReadings: currentGrainSensorReadings,
                        ),
                      );
                    },
                  ),
                  StreamBuilder<Map<String, dynamic>>(
                    stream: _realtimeStreamController.stream,
                    builder: (context, snapshot) {
                      bool newStirrerStatus = stirrerStatus;
                      if (snapshot.hasData && snapshot.data != null) {
                        final data = snapshot.data!;
                        for (var reading
                            in (data['now_sensors']['data'] as List? ?? [])) {
                          final sensorReading = SensorReading.fromJson(reading);
                          if (sensorReading.stirrerStatus != null) {
                            newStirrerStatus = sensorReading.stirrerStatus!;
                          }
                        }
                      }

                      return SensorInfoCard(
                        icon: MaterialSymbols.sync_rounded,
                        title: 'Status Pengaduk',
                        value: newStirrerStatus ? 'Aktif' : 'Nonaktif',
                        type: 'stirrerStatus',
                        delay: 400.ms,
                        onTap: () => SensorDetailsModal.show(
                          context: context,
                          type: 'stirrerStatus',
                          initialReadings: initialGrainSensorReadings,
                          currentReadings: currentGrainSensorReadings,
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 16),
                ],
              ),
            ),
            if (isDryingActive &&
                !statusMessage!.contains('pending') &&
                !_isGrainTypeNull)
              _buildDryingDetailsPanel(context),
          ],
        ),
      ),
    );
  }
}