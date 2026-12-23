import 'package:flutter/material.dart';
import 'package:iconify_flutter/iconify_flutter.dart';
import 'package:iconify_flutter/icons/material_symbols.dart';
import 'package:modal_bottom_sheet/modal_bottom_sheet.dart';
import '../screens/drying_screen.dart';

class SensorDetailsModal {
  static void show({
    required BuildContext context,
    required String type,
    required List<SensorReading> initialReadings,
    required List<SensorReading> currentReadings,
    double? aggregatedGrainTemp,
    double? aggregatedMoistureContent,
    double? aggregatedRoomTemp,
    double? targetMoisture,
  }) {
    String title;
    String iconData;
    List<Widget> detailsContent = [];

    switch (type) {
      case 'grainTemp':
        title = 'Detail Suhu Gabah';
        iconData = MaterialSymbols.thermostat;
        detailsContent.add(_buildSectionHeader('Suhu Gabah Awal'));
        if (initialReadings.isNotEmpty) {
          double initialAggregatedGrainTemp = initialReadings
              .where((e) => e.grainTemperature != null && e.grainTemperature! > 0)
              .map((e) => e.grainTemperature!)
              .fold(0.0, (sum, item) => sum + item) /
              initialReadings.where((e) => e.grainTemperature != null && e.grainTemperature! > 0).length;
          detailsContent.add(_buildDetailRow('Rata-rata Awal',
              initialAggregatedGrainTemp > 0 ? '${initialAggregatedGrainTemp.toStringAsFixed(2)}°C' : 'Data tidak tersedia'));
          detailsContent.add(const SizedBox(height: 5));
          for (var reading in initialReadings) {
            if (reading.deviceName.contains('Tombak') && reading.grainTemperature != null) {
              detailsContent.add(_buildDetailRow(
                  reading.deviceName, '${reading.grainTemperature!.toStringAsFixed(2)}°C'));
            }
          }
        } else {
          detailsContent.add(_buildDetailRow('Rata-rata Awal', 'Data tidak tersedia'));
        }
        detailsContent.add(const Divider(height: 15));
        detailsContent.add(_buildSectionHeader('Suhu Gabah Saat Ini'));
        if (currentReadings.isNotEmpty) {
          detailsContent.add(_buildDetailRow('Rata-rata Saat Ini',
              aggregatedGrainTemp != null && aggregatedGrainTemp > 0
                  ? '${aggregatedGrainTemp.toStringAsFixed(2)}°C'
                  : 'Data tidak tersedia'));
          detailsContent.add(const SizedBox(height: 5));
          for (var reading in currentReadings) {
            if (reading.deviceName.contains('Tombak') && reading.grainTemperature != null) {
              detailsContent.add(_buildDetailRow(
                  reading.deviceName, '${reading.grainTemperature!.toStringAsFixed(2)}°C'));
            }
          }
        } else {
          detailsContent.add(_buildDetailRow('Rata-rata Saat Ini', 'Data tidak tersedia'));
        }
        break;

      case 'moistureContent':
        title = 'Detail Kadar Air Gabah';
        iconData = MaterialSymbols.water_drop_outline_rounded;
        detailsContent.add(_buildSectionHeader('Kadar Air Gabah Awal'));
        if (initialReadings.isNotEmpty) {
          double initialAggregatedMoistureContent = initialReadings
              .where((e) => e.grainMoisture != null && e.grainMoisture! > 0)
              .map((e) => e.grainMoisture!)
              .fold(0.0, (sum, item) => sum + item) /
              initialReadings.where((e) => e.grainMoisture != null && e.grainMoisture! > 0).length;
          detailsContent.add(_buildDetailRow('Rata-rata Awal',
              initialAggregatedMoistureContent > 0 ? '${initialAggregatedMoistureContent.toStringAsFixed(2)}%' : 'Data tidak tersedia'));
          detailsContent.add(const SizedBox(height: 5));
          for (var reading in initialReadings) {
            if (reading.deviceName.contains('Tombak') && reading.grainMoisture != null) {
              detailsContent.add(_buildDetailRow(
                  reading.deviceName, '${reading.grainMoisture!.toStringAsFixed(2)}%'));
            }
          }
        } else {
          detailsContent.add(_buildDetailRow('Rata-rata Awal', 'Data tidak tersedia'));
        }
        detailsContent.add(const Divider(height: 15));
        detailsContent.add(_buildSectionHeader('Kadar Air Gabah Saat Ini'));
        if (currentReadings.isNotEmpty) {
          detailsContent.add(_buildDetailRow('Rata-rata Saat Ini',
              aggregatedMoistureContent != null && aggregatedMoistureContent > 0
                  ? '${aggregatedMoistureContent.toStringAsFixed(2)}%'
                  : 'Data tidak tersedia'));
          detailsContent.add(const SizedBox(height: 5));
          for (var reading in currentReadings) {
            if (reading.deviceName.contains('Tombak') && reading.grainMoisture != null) {
              detailsContent.add(_buildDetailRow(
                  reading.deviceName, '${reading.grainMoisture!.toStringAsFixed(2)}%'));
            }
          }
          detailsContent.add(const SizedBox(height: 5));
          detailsContent.add(_buildDetailRow('Target Kadar Air',
              targetMoisture != null ? '${targetMoisture.toStringAsFixed(1)}%' : 'Data tidak tersedia'));
        } else {
          detailsContent.add(_buildDetailRow('Rata-rata Saat Ini', 'Data tidak tersedia'));
        }
        break;

      case 'roomTemp':
        title = 'Detail Suhu Ruangan';
        iconData = MaterialSymbols.ac_unit_rounded;
        detailsContent.add(_buildSectionHeader('Suhu Ruangan Awal'));
        if (initialReadings.isNotEmpty) {
          final validReadings = initialReadings
              .where((e) => e.roomTemperature != null && e.roomTemperature! > 0);
          if (validReadings.isNotEmpty) {
            double initialRoomTemp = validReadings
                .map((e) => e.roomTemperature!)
                .fold(0.0, (sum, item) => sum + item) /
                validReadings.length;
            detailsContent.add(_buildDetailRow('Rata-rata Awal',
                initialRoomTemp > 0 ? '${initialRoomTemp.toStringAsFixed(2)}°C' : 'Data tidak tersedia'));
            detailsContent.add(const SizedBox(height: 5));
            for (var reading in initialReadings) {
              if (reading.roomTemperature != null) {
                detailsContent.add(_buildDetailRow(
                    reading.deviceName, '${reading.roomTemperature!.toStringAsFixed(2)}°C'));
              }
            }
          } else {
            detailsContent.add(_buildDetailRow('Rata-rata Awal', 'Data tidak tersedia'));
          }
        } else {
          detailsContent.add(_buildDetailRow('Rata-rata Awal', 'Data tidak tersedia'));
        }
        detailsContent.add(const Divider(height: 15));
        detailsContent.add(_buildSectionHeader('Suhu Ruangan Saat Ini'));
        if (currentReadings.isNotEmpty) {
          final validReadings = currentReadings
              .where((e) => e.roomTemperature != null && e.roomTemperature! > 0);
          if (validReadings.isNotEmpty) {
            detailsContent.add(_buildDetailRow('Rata-rata Saat Ini',
                aggregatedRoomTemp != null && aggregatedRoomTemp > 0
                    ? '${aggregatedRoomTemp.toStringAsFixed(2)}°C'
                    : 'Data tidak tersedia'));
            detailsContent.add(const SizedBox(height: 5));
            for (var reading in currentReadings) {
              if (reading.roomTemperature != null) {
                detailsContent.add(_buildDetailRow(
                    reading.deviceName, '${reading.roomTemperature!.toStringAsFixed(2)}°C'));
              }
            }
          } else {
            detailsContent.add(_buildDetailRow('Rata-rata Saat Ini', 'Data tidak tersedia'));
          }
        } else {
          detailsContent.add(_buildDetailRow('Rata-rata Saat Ini', 'Data tidak tersedia'));
        }
        break;

      case 'burningTemp':
        title = 'Detail Suhu Pembakaran';
        iconData = MaterialSymbols.local_fire_department_rounded;
        detailsContent.add(_buildSectionHeader('Suhu Pembakaran Awal'));
        if (initialReadings.isNotEmpty) {
          final burningSensor = initialReadings
              .firstWhere((e) => e.deviceName.contains('Pembakaran'), orElse: () => SensorReading(deviceId: 0, deviceName: 'Unknown', timestamp: DateTime.now()));
          if (burningSensor.burningTemperature != null) {
            detailsContent.add(_buildDetailRow(
                'Sensor Pembakaran', '${burningSensor.burningTemperature!.toStringAsFixed(2)}°C'));
          } else {
            detailsContent.add(_buildDetailRow('Sensor Pembakaran', 'Data tidak tersedia'));
          }
        } else {
          detailsContent.add(_buildDetailRow('Sensor Pembakaran', 'Data tidak tersedia'));
        }
        detailsContent.add(const Divider(height: 15));
        detailsContent.add(_buildSectionHeader('Suhu Pembakaran Saat Ini'));
        if (currentReadings.isNotEmpty) {
          final burningSensor = currentReadings
              .firstWhere((e) => e.deviceName.contains('Pembakaran'), orElse: () => SensorReading(deviceId: 0, deviceName: 'Unknown', timestamp: DateTime.now()));
          if (burningSensor.burningTemperature != null) {
            detailsContent.add(_buildDetailRow(
                'Sensor Pembakaran', '${burningSensor.burningTemperature!.toStringAsFixed(2)}°C'));
          } else {
            detailsContent.add(_buildDetailRow('Sensor Pembakaran', 'Data tidak tersedia'));
          }
        } else {
          detailsContent.add(_buildDetailRow('Sensor Pembakaran', 'Data tidak tersedia'));
        }
        break;

      case 'stirrerStatus':
        title = 'Detail Status Pengaduk';
        iconData = MaterialSymbols.sync_rounded;
        detailsContent.add(_buildSectionHeader('Status Pengaduk Awal'));
        if (initialReadings.isNotEmpty) {
          final stirrerSensor = initialReadings
              .firstWhere((e) => e.stirrerStatus != null, orElse: () => SensorReading(deviceId: 0, deviceName: 'Unknown', timestamp: DateTime.now()));
          if (stirrerSensor.stirrerStatus != null) {
            detailsContent.add(_buildDetailRow(
                'Status', stirrerSensor.stirrerStatus! ? 'Aktif' : 'Nonaktif'));
          } else {
            detailsContent.add(_buildDetailRow('Status', 'Data tidak tersedia'));
          }
        } else {
          detailsContent.add(_buildDetailRow('Status', 'Data tidak tersedia'));
        }
        detailsContent.add(const Divider(height: 15));
        detailsContent.add(_buildSectionHeader('Status Pengaduk Saat Ini'));
        if (currentReadings.isNotEmpty) {
          final stirrerSensor = currentReadings
              .firstWhere((e) => e.stirrerStatus != null, orElse: () => SensorReading(deviceId: 0, deviceName: 'Unknown', timestamp: DateTime.now()));
          if (stirrerSensor.stirrerStatus != null) {
            detailsContent.add(_buildDetailRow(
                'Status', stirrerSensor.stirrerStatus! ? 'Aktif' : 'Nonaktif'));
          } else {
            detailsContent.add(_buildDetailRow('Status', 'Data tidak tersedia'));
          }
        } else {
          detailsContent.add(_buildDetailRow('Status', 'Data tidak tersedia'));
        }
        break;

      default:
        title = 'Detail';
        iconData = MaterialSymbols.info_outline_rounded;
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
          maxHeight: MediaQuery.of(context).size.height * 0.8,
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
                        Iconify(
                          iconData,
                          size: 24,
                          color: const Color(0xFF1E3A8A),
                        ),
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

  static Widget _buildSectionHeader(String title) {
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

  static Widget _buildDetailRow(String label, String value) {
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
            flex: 4,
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
}