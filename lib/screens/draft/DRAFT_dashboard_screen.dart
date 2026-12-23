import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:http/http.dart' as http;
import 'package:iconify_flutter/iconify_flutter.dart';
import 'package:iconify_flutter/icons/material_symbols.dart';
import 'package:modal_bottom_sheet/modal_bottom_sheet.dart';
import '../../widgets/prediction_form.dart';
import 'package:flutter/services.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Map<String, dynamic> sensorData = {
    'grainTemp': 0.0,
    'moistureContent': 0.0,
    'roomTemp': 0.0,
    'estimatedTime': 0,
    'initialGrainTemp': 0.0,
    'initialRoomTemp': 0.0,
  };
  bool isDryingActive = false;
  Timer? _timer;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    // fetchSensorData();
    // _timer = Timer.periodic(const Duration(seconds: 5), (timer) {
    //   if (mounted) {
    //     fetchSensorData();
    //   }
    // });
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
          .get(Uri.parse('http://192.168.1.6:3000/data'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (mounted) {
          setState(() {
            if (sensorData['grainTemp'] == 0.0) {
              sensorData['initialGrainTemp'] =
                  data['GrainTemperature']?.toDouble() ?? 0.0;
            }
            if (sensorData['roomTemp'] == 0.0) {
              sensorData['initialRoomTemp'] =
                  data['RoomTemperature']?.toDouble() ?? 0.0;
            }
            sensorData['grainTemp'] =
                data['GrainTemperature']?.toDouble() ?? 0.0;
            sensorData['moistureContent'] =
                data['GrainMoisture']?.toDouble() ?? 0.0;
            sensorData['roomTemp'] = data['RoomTemperature']?.toDouble() ?? 0.0;
            calculateDryingTime();
          });
        }
      }
    } catch (error) {
      // print('Error fetching sensor data: $error');
    }
  }

  void calculateDryingTime({double? targetMoisture}) {
    final effectiveTargetMoisture = targetMoisture ?? 14.0;
    final moistureDiff = sensorData['moistureContent'] - effectiveTargetMoisture;
    final tempDiff = sensorData['grainTemp'] - sensorData['roomTemp'];

    if (tempDiff != 0 && moistureDiff > 0) {
      final dryingTime = (moistureDiff * 60) / tempDiff;
      if (mounted) {
        setState(() {
          sensorData['estimatedTime'] = dryingTime > 0 ? dryingTime.round() : 0;
        });
      }
    } else {
      if (mounted) {
        setState(() {
          sensorData['estimatedTime'] = 0;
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
          onPredict: (String grainType, double grainWeight, double targetMoisture) {
            calculateDryingTime(targetMoisture: targetMoisture);
            toggleDrying();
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
    List<Widget> details = [];
    switch (type) {
      case 'grainTemp':
        title = 'Detail Suhu Gabah';
        icon = MaterialSymbols.thermostat;
        details = [
          _buildDetailRow('Suhu Gabah Awal',
              '${sensorData['initialGrainTemp'].toStringAsFixed(2)}°C'),
          _buildDetailRow('Suhu Gabah Saat Ini',
              '${sensorData['grainTemp'].toStringAsFixed(2)}°C'),
        ];
        break;
      case 'roomTemp':
        title = 'Detail Suhu Ruangan';
        icon = MaterialSymbols.ac_unit_rounded;
        details = [
          _buildDetailRow('Suhu Ruangan Awal',
              '${sensorData['initialRoomTemp'].toStringAsFixed(2)}°C'),
          _buildDetailRow('Suhu Ruangan Saat Ini',
              '${sensorData['roomTemp'].toStringAsFixed(2)}°C'),
        ];
        break;
      case 'estimatedTime':
        title = 'Detail Estimasi Waktu Pengeringan';
        icon = MaterialSymbols.hourglass_empty_rounded;
        details = [
          _buildDetailRow(
              'Estimasi Waktu', '${sensorData['estimatedTime']} Menit'),
          _buildDetailRow('Target Kadar Air', '14.0%'),
        ];
        break;
      default:
        title = 'Detail';
        icon = MaterialSymbols.info_outline_rounded;
        details = [];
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
      builder: (context) => SingleChildScrollView(
        controller: ModalScrollController.of(context),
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
              ...details,
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 16,
              color: Color(0xFF333333),
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              color: Color(0xFF1E3A8A),
              fontWeight: FontWeight.w600,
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

    return Scaffold(
      body: Container(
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
                        const SizedBox(height: 15),
                        Container(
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
                                  'Kadar Air Gabah: ${sensorData['moistureContent'].toStringAsFixed(2)}%',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: subFontSize * 0.95,
                                    color: Colors.white,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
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
                        value:
                            '${sensorData['grainTemp'].toStringAsFixed(2)}°C',
                        type: 'grainTemp',
                        delay: 100.ms,
                      ),
                      _buildSensorInfoCard(
                        icon: MaterialSymbols.ac_unit_rounded,
                        title: 'Suhu Ruangan',
                        value: '${sensorData['roomTemp'].toStringAsFixed(2)}°C',
                        type: 'roomTemp',
                        delay: 200.ms,
                      ),
                      _buildSensorInfoCard(
                        icon: MaterialSymbols.hourglass_empty_rounded,
                        title: 'Estimasi Waktu Pengeringan',
                        value: '${sensorData['estimatedTime']} Menit',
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
              border: Border.all(color: const Color(0xFF1E3A8A).withOpacity(0.1), width: 1),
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
                        ),
                        const SizedBox(height: 5),
                        Text(
                          value,
                          style: TextStyle(
                            fontWeight: FontWeight.w500,
                            fontSize: sensorValueFontSize,
                            color: const Color(0xFF333333),
                          ),
                          overflow: TextOverflow.ellipsis,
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