import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:http/http.dart' as http;
import 'package:iconify_flutter/iconify_flutter.dart';
import 'package:iconify_flutter/icons/material_symbols.dart';
import 'package:modal_bottom_sheet/modal_bottom_sheet.dart';
import '../widgets/prediction_form.dart';

// Model untuk merepresentasikan data dari masing-masing sensor
class SensorReading {
  final int deviceId;
  final String deviceName;
  final String location;
  final String deviceType;
  final double? grainMoisture;
  final double? grainTemperature;
  final double? roomTemperature;
  final DateTime timestamp;

  SensorReading({
    required this.deviceId,
    required this.deviceName,
    required this.location,
    required this.deviceType,
    this.grainMoisture,
    this.grainTemperature,
    this.roomTemperature,
    required this.timestamp,
  });

  factory SensorReading.fromJson(Map<String, dynamic> json) {
    return SensorReading(
      deviceId: json['device_id'],
      deviceName: json['device_name'] ?? 'Unknown Device',
      location: json['location'] ?? 'Unknown Location',
      deviceType: json['device_type'],
      grainMoisture: json['kadar_air_gabah']?.toDouble(),
      grainTemperature: json['suhu_gabah']?.toDouble(),
      roomTemperature: json['suhu_ruangan']?.toDouble(),
      timestamp: DateTime.parse(json['timestamp']),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  // Menggunakan List untuk menyimpan multiple sensor readings
  List<SensorReading> currentGrainSensorReadings = [];
  SensorReading? currentRoomSensorReading;

  // Data ini akan menyimpan nilai agregat atau yang dihitung
  double aggregatedGrainTemp = 0.0;
  double aggregatedMoistureContent = 0.0;
  double aggregatedRoomTemp = 0.0;
  int estimatedTime = 0;

  // Nilai awal untuk detail modal dan perbandingan
  List<SensorReading> initialGrainSensorReadings = []; // Tambah ini
  SensorReading? initialRoomSensorReading; // Tambah ini

  bool isDryingActive = false;
  Timer? _timer;
  final ScrollController _scrollController = ScrollController();
  bool _useRandomData =
      false; // Flag untuk menentukan apakah menggunakan data random

  @override
  void initState() {
    super.initState();
    fetchSensorData(); // Panggil sekali saat init
    _timer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (mounted) {
        if (_useRandomData) {
          _generateRandomData(); // Gunakan data random jika fetch gagal
        } else {
          fetchSensorData(); // Coba fetch data dari API
        }
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> fetchSensorData() async {
    try {
      final response = await http
          .get(Uri.parse(
              'http://192.168.1.6:3000/data')) // Sesuaikan dengan endpoint API Anda
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final List<dynamic> rawData = jsonDecode(response.body);
        List<SensorReading> fetchedGrainReadings = [];
        SensorReading? fetchedRoomReading;

        for (var item in rawData) {
          final reading = SensorReading.fromJson(item);
          if (reading.deviceType == 'grain_sensor') {
            fetchedGrainReadings.add(reading);
          } else if (reading.deviceType == 'room_sensor') {
            fetchedRoomReading = reading;
          }
        }

        if (mounted) {
          setState(() {
            _useRandomData = false;
            // Simpan nilai awal hanya jika ini adalah fetch pertama
            if (initialGrainSensorReadings.isEmpty) {
              initialGrainSensorReadings = List.from(fetchedGrainReadings);
            }
            if (initialRoomSensorReading == null &&
                fetchedRoomReading != null) {
              initialRoomSensorReading = fetchedRoomReading;
            }

            currentGrainSensorReadings = fetchedGrainReadings;
            currentRoomSensorReading = fetchedRoomReading;

            // Hitung rata-rata atau ambil nilai agregat untuk tampilan dashboard
            double totalGrainTemp = 0.0;
            double totalMoistureContent = 0.0;
            for (var reading in currentGrainSensorReadings) {
              totalGrainTemp += reading.grainTemperature ?? 0.0;
              totalMoistureContent += reading.grainMoisture ?? 0.0;
            }

            if (currentGrainSensorReadings.isNotEmpty) {
              aggregatedGrainTemp =
                  totalGrainTemp / currentGrainSensorReadings.length;
              aggregatedMoistureContent =
                  totalMoistureContent / currentGrainSensorReadings.length;
            } else {
              aggregatedGrainTemp = 0.0;
              aggregatedMoistureContent = 0.0;
            }

            aggregatedRoomTemp =
                currentRoomSensorReading?.roomTemperature ?? 0.0;
            calculateDryingTime();
          });
        }
      } else {
        _useRandomData = true;
        _generateRandomData();
      }
    } catch (error) {
      debugPrint('Error fetching sensor data: $error');
      if (mounted) {
        setState(() {
          _useRandomData = true;
        });
        _generateRandomData();
      }
    }
  }

  void _generateRandomData() {
    final random = Random();
    if (mounted) {
      setState(() {
        List<SensorReading> generatedGrainReadings = [];
        for (int i = 1; i <= 4; i++) {
          generatedGrainReadings.add(
            SensorReading(
              deviceId: i,
              deviceName: 'Sensor Sudut $i',
              location: 'Sudut Gabah $i',
              deviceType: 'grain_sensor',
              grainTemperature: (random.nextDouble() * 10 + 30), // 30-40°C
              grainMoisture: (random.nextDouble() * 10 + 20), // 20-30%
              timestamp: DateTime.now(),
            ),
          );
        }

        // Simpan nilai awal random jika ini adalah fetch pertama atau random data pertama
        if (initialGrainSensorReadings.isEmpty) {
          initialGrainSensorReadings = List.from(generatedGrainReadings);
        }
        initialRoomSensorReading ??= SensorReading(
            deviceId: 5,
            deviceName: 'Panel IoT',
            location: 'Ruangan Pengering',
            deviceType: 'room_sensor',
            roomTemperature: (random.nextDouble() * 5 + 25), // 25-30°C
            timestamp: DateTime.now(),
          );

        currentGrainSensorReadings = generatedGrainReadings;
        currentRoomSensorReading = SensorReading(
          // Update current room sensor even if initial exists
          deviceId: 5,
          deviceName: 'Panel IoT',
          location: 'Ruangan Pengering',
          deviceType: 'room_sensor',
          roomTemperature: (random.nextDouble() * 5 + 25), // 25-30°C
          timestamp: DateTime.now(),
        );

        // Hitung rata-rata untuk tampilan dashboard
        double totalGrainTemp = 0.0;
        double totalMoistureContent = 0.0;
        for (var reading in currentGrainSensorReadings) {
          totalGrainTemp += reading.grainTemperature ?? 0.0;
          totalMoistureContent += reading.grainMoisture ?? 0.0;
        }

        if (currentGrainSensorReadings.isNotEmpty) {
          aggregatedGrainTemp =
              totalGrainTemp / currentGrainSensorReadings.length;
          aggregatedMoistureContent =
              totalMoistureContent / currentGrainSensorReadings.length;
        } else {
          aggregatedGrainTemp = 0.0;
          aggregatedMoistureContent = 0.0;
        }

        aggregatedRoomTemp = currentRoomSensorReading?.roomTemperature ?? 0.0;

        calculateDryingTime();
      });
    }
  }

  void calculateDryingTime({double? targetMoisture}) {
    final effectiveTargetMoisture = targetMoisture ?? 14.0;
    // Menggunakan kadar air rata-rata dari semua sensor gabah untuk estimasi
    final moistureDiff = aggregatedMoistureContent - effectiveTargetMoisture;
    final tempDiff = aggregatedGrainTemp -
        aggregatedRoomTemp; // Suhu gabah rata-rata vs suhu ruangan

    if (tempDiff != 0 && moistureDiff > 0) {
      final dryingTime = (moistureDiff * 60) / tempDiff;
      if (mounted) {
        setState(() {
          estimatedTime = dryingTime > 0 ? dryingTime.round() : 0;
        });
      }
    } else {
      if (mounted) {
        setState(() {
          estimatedTime = 0;
        });
      }
    }
  }

  void toggleDrying() {
    setState(() {
      isDryingActive = !isDryingActive;
    });
  }

  void _showPredictionFormModal(BuildContext context) {
    showMaterialModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => SingleChildScrollView(
        controller: ModalScrollController.of(context),
        child: PredictionForm(
          onCancel: () {
            Navigator.pop(context);
          },
          onPredict:
              (String grainType, double grainWeight, double targetMoisture) {
            calculateDryingTime(targetMoisture: targetMoisture);
            toggleDrying(); // Mengaktifkan status pengeringan saat prediksi dimulai
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Prediksi dimulai: $grainType, ${grainWeight}kg, Target $targetMoisture%',
                ),
                backgroundColor: const Color(0xFF1E3A8A),
              ),
            );
          },
        ),
      ),
    );
  }

  void _showSensorDetailsModal(BuildContext context, String type) {
    String title;
    String icon;
    List<Widget> detailsContent = [];

    switch (type) {
      case 'grainTemp':
        title = 'Detail Suhu Gabah';
        icon = MaterialSymbols.thermostat;

        detailsContent.add(_buildSectionHeader('Suhu Gabah Awal'));
        if (initialGrainSensorReadings.isNotEmpty) {
          double initialAggregatedGrainTemp = initialGrainSensorReadings
                  .map((e) => e.grainTemperature ?? 0.0)
                  .reduce((a, b) => a + b) /
              initialGrainSensorReadings.length;
          detailsContent.add(_buildDetailRow('Rata-rata Awal',
              '${initialAggregatedGrainTemp.toStringAsFixed(2)}°C'));
          detailsContent.add(const SizedBox(height: 5));
          for (var reading in initialGrainSensorReadings) {
            detailsContent.add(_buildDetailRow(
                '${reading.deviceName} (${reading.location})',
                '${(reading.grainTemperature ?? 0.0).toStringAsFixed(2)}°C'));
          }
        } else {
          detailsContent
              .add(_buildDetailRow('Rata-rata Awal', 'Data tidak tersedia'));
        }
        detailsContent.add(const Divider(height: 15));

        detailsContent
            .add(_buildSectionHeader('Suhu Gabah Saat Ini'));
        detailsContent.add(_buildDetailRow('Rata-rata Saat Ini',
            '${aggregatedGrainTemp.toStringAsFixed(2)}°C'));
        detailsContent.add(const SizedBox(height: 5));
        for (var reading in currentGrainSensorReadings) {
          detailsContent.add(_buildDetailRow(
              '${reading.deviceName} (${reading.location})',
              '${(reading.grainTemperature ?? 0.0).toStringAsFixed(2)}°C'));
        }
        break;

      case 'moistureContent':
        title = 'Detail Kadar Air Gabah';
        icon = MaterialSymbols.water_drop_outline_rounded;

        detailsContent
            .add(_buildSectionHeader('Kadar Air Gabah Awal'));
        if (initialGrainSensorReadings.isNotEmpty) {
          double initialAggregatedMoistureContent = initialGrainSensorReadings
                  .map((e) => e.grainMoisture ?? 0.0)
                  .reduce((a, b) => a + b) /
              initialGrainSensorReadings.length;
          detailsContent.add(_buildDetailRow('Rata-rata Awal',
              '${initialAggregatedMoistureContent.toStringAsFixed(2)}%'));
          detailsContent.add(const SizedBox(height: 5));
          for (var reading in initialGrainSensorReadings) {
            detailsContent.add(_buildDetailRow(
                '${reading.deviceName} (${reading.location})',
                '${(reading.grainMoisture ?? 0.0).toStringAsFixed(2)}%'));
          }
        } else {
          detailsContent.add(_buildDetailRow('Rata-rata Awal', 'Data tidak tersedia'));
        }
        detailsContent.add(const Divider(height: 15));

        detailsContent
            .add(_buildSectionHeader('Kadar Air Gabah Saat Ini'));
        detailsContent.add(_buildDetailRow('Rata-rata Saat Ini',
            '${aggregatedMoistureContent.toStringAsFixed(2)}%'));
        detailsContent.add(const SizedBox(height: 5));
        for (var reading in currentGrainSensorReadings) {
          detailsContent.add(_buildDetailRow(
              '${reading.deviceName} (${reading.location})',
              '${(reading.grainMoisture ?? 0.0).toStringAsFixed(2)}%'));
        }
        break;

      case 'roomTemp':
        title = 'Detail Suhu Ruangan';
        icon = MaterialSymbols.ac_unit_rounded;
        detailsContent.add(_buildDetailRow('Suhu Ruangan Awal',
            '${(initialRoomSensorReading?.roomTemperature ?? 0.0).toStringAsFixed(2)}°C'));
        detailsContent.add(_buildDetailRow('Suhu Ruangan Saat Ini',
            '${(currentRoomSensorReading?.roomTemperature ?? 0.0).toStringAsFixed(2)}°C'));
        break;

      case 'estimatedTime':
        title = 'Detail Estimasi Waktu Pengeringan';
        icon = MaterialSymbols.hourglass_empty_rounded;
        detailsContent = [
          _buildDetailRow('Estimasi Waktu', '$estimatedTime Menit'),
          _buildDetailRow('Target Kadar Air', '14.0%'),
        ];
        break;
      default:
        title = 'Detail';
        icon = MaterialSymbols.info_outline_rounded;
        detailsContent = [];
    }

    showMaterialModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
      ),
      builder: (context) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height *
              0.8, // Maksimal 80% tinggi layar
        ),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Row(
                      children: [
                        Iconify(icon, size: 24, color: const Color(0xFF1E3A8A)),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 18,
                              color: Color(0xFF1E3A8A),
                            ),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Iconify(
                      MaterialSymbols.close_rounded,
                      color: Color(0xFF1E3A8A),
                      size: 26,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 15),
              Flexible(
                child: SingleChildScrollView(
                  controller: ModalScrollController.of(context),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: detailsContent,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Widget baru untuk header section dalam modal detail
  Widget _buildSectionHeader(String title) {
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

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            flex: 7,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 16,
                color: Color(0xFF333333),
                fontWeight: FontWeight.w500,
              ),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            flex: 3,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 16,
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

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;
    final double screenHeight = MediaQuery.of(context).size.height;
    final double paddingHorizontal = screenWidth * 0.05;

    double titleFontSize = 22;
    double statusFontSize = 18;
    double subFontSize = 14;
    double buttonFontSize = 14;
    final double fixedContainerHeight =
        (screenHeight * 0.30).clamp(220.0, 320.0);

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
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.symmetric(
                  horizontal: paddingHorizontal, vertical: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'GrainDryer',
                    style: TextStyle(
                      fontSize: titleFontSize,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1E3A8A),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: fixedContainerHeight,
              child: Container(
                margin: EdgeInsets.symmetric(horizontal: paddingHorizontal),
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
                padding: EdgeInsets.all(subFontSize * 1.2),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SmartFarm',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: titleFontSize * 0.7,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Status Pengeringan',
                        style: TextStyle(
                          fontWeight: FontWeight.w400,
                          fontSize: subFontSize,
                          color: const Color.fromARGB(255, 219, 231, 255),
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
                                  ? MaterialSymbols.check_circle_outline_rounded
                                  : MaterialSymbols.cancel_outline_rounded,
                              size: statusFontSize * 0.7,
                              color: isDryingActive
                                  ? const Color(0xFF4D94FF)
                                  : const Color(0xFFFF4D4D),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 15),
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => _showSensorDetailsModal(
                              context, 'moistureContent'),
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
                                  MaterialSymbols.water_drop_outline_rounded,
                                  size: 20,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    // Tampilkan rata-rata kadar air di sini
                                    'Kadar Air Gabah (Rata-rata): ${aggregatedMoistureContent.toStringAsFixed(2)}%',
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
                            onTap: () {
                              if (isDryingActive) {
                                toggleDrying();
                              } else {
                                _showPredictionFormModal(context);
                              }
                            },
                            splashColor: Colors.white.withOpacity(0.4),
                            highlightColor: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(12),
                            child: Ink(
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.25),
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
                                  child: Text(
                                    isDryingActive ? 'STOP' : 'MULAI',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: buttonFontSize * 0.95,
                                      color: Colors.white,
                                      letterSpacing: 0.5,
                                    ),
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
            Expanded(
              child: SingleChildScrollView(
                controller: _scrollController,
                padding: EdgeInsets.only(
                    top: 20,
                    left: paddingHorizontal,
                    right: paddingHorizontal,
                    bottom: 80),
                child: Column(
                  children: [
                    _buildSensorInfoCard(
                      icon: MaterialSymbols.thermostat,
                      title: 'Suhu Gabah',
                      // Tampilkan rata-rata suhu gabah di kartu utama
                      value: '${aggregatedGrainTemp.toStringAsFixed(2)}°C',
                      type: 'grainTemp',
                      delay: 100.ms,
                    ),
                    _buildSensorInfoCard(
                      icon: MaterialSymbols.ac_unit_rounded,
                      title: 'Suhu Ruangan',
                      // Tampilkan suhu ruangan di kartu utama
                      value: '${aggregatedRoomTemp.toStringAsFixed(2)}°C',
                      type: 'roomTemp',
                      delay: 200.ms,
                    ),
                    _buildSensorInfoCard(
                      icon: MaterialSymbols.hourglass_empty_rounded,
                      title: 'Estimasi Waktu Pengeringan',
                      value: '$estimatedTime Menit',
                      type: 'estimatedTime',
                      delay: 300.ms,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSensorInfoCard({
    required String icon,
    required String title,
    required String value,
    required String type,
    required Duration delay,
  }) {
    double sensorTitleFontSize = 14;
    double sensorValueFontSize = 13;
    double subFontSize = 14;

    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showSensorDetailsModal(context, type),
          splashColor: const Color(0xFF1E3A8A).withOpacity(0.2),
          highlightColor: const Color(0xFF1E3A8A).withOpacity(0.1),
          borderRadius: BorderRadius.circular(15),
          child: Ink(
            decoration: BoxDecoration(
              color: const Color(0xFF1E3A8A).withOpacity(0.05),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                  color: const Color(0xFF1E3A8A).withOpacity(0.1), width: 1),
            ),
            child: Container(
              padding: EdgeInsets.all(subFontSize * 1.0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Iconify(
                    icon,
                    size: 24,
                    color: const Color(0xFF1E3A8A),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: sensorTitleFontSize,
                            color: const Color(0xFF1E3A8A),
                          ),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                        const SizedBox(height: 5),
                        Text(
                          value, // Ini akan menampilkan nilai agregat/rata-rata
                          style: TextStyle(
                            fontWeight: FontWeight.w500,
                            fontSize: sensorValueFontSize,
                            color: const Color(0xFF333333),
                          ),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      ],
                    ),
                  ),
                  const Iconify(
                    MaterialSymbols.chevron_right_rounded,
                    color: Color(0xFF999999),
                    size: 22,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ).animate().fadeIn(duration: 500.ms, delay: delay).slideX(
        begin: -0.1,
        duration: 400.ms,
        delay: delay,
        curve: Curves.easeOutCubic);
  }
}
