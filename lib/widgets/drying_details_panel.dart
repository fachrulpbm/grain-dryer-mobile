import 'package:flutter/material.dart';
import 'package:iconify_flutter/iconify_flutter.dart';
import 'package:iconify_flutter/icons/material_symbols.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';
import 'package:intl/intl.dart';

class DryingDetailsPanel extends StatelessWidget {
  final PanelController panelController;
  final int estimatedTime;
  final DateTime? startedAt;
  final double aggregatedMoistureContent;
  final double targetMoisture;

  const DryingDetailsPanel({
    super.key,
    required this.panelController,
    required this.estimatedTime,
    required this.startedAt,
    required this.aggregatedMoistureContent,
    required this.targetMoisture,
  });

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

  String _formatDuration(int minutes) {
    if (minutes <= 0) return 'Data tidak tersedia';
    final hours = minutes ~/ 60;
    final remainingMinutes = minutes % 60;
    return hours > 0
        ? '$hours Jam${remainingMinutes > 0 ? ' $remainingMinutes Menit' : ''}'
        : '$remainingMinutes Menit';
  }

  String _formatDateTime(DateTime? dateTime) {
    if (dateTime == null) return 'Data tidak tersedia';
    return DateFormat('dd MMM yyyy, HH:mm').format(dateTime);
  }

  String _formatElapsedTime(DateTime? startedAt) {
    if (startedAt == null) return 'Belum dimulai';
    final duration = DateTime.now().difference(startedAt).inMinutes;
    final hours = duration ~/ 60;
    final minutes = duration % 60;
    return hours > 0
        ? '$hours Jam${minutes > 0 ? ' $minutes Menit' : ''}'
        : minutes > 0
            ? '$minutes Menit'
            : '0 Menit';
  }

  @override
  Widget build(BuildContext context) {
    final double screenHeight = MediaQuery.of(context).size.height;
    final double navBarHeight = (screenHeight * 0.08).clamp(60.0, 85.0) + 8.0;
    final DateTime? estimatedFinishTime = startedAt != null && estimatedTime > 0
        ? startedAt!.add(Duration(minutes: estimatedTime))
        : null;

    // Logging untuk debugging
    print('Rendering DryingDetailsPanel with: '
        'estimatedTime=$estimatedTime, '
        'startedAt=$startedAt, '
        'aggregatedMoistureContent=$aggregatedMoistureContent, '
        'targetMoisture=$targetMoisture');

    return SlidingUpPanel(
      controller: panelController,
      minHeight: navBarHeight + 65,
      maxHeight: screenHeight * 0.5,
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(20),
        topRight: Radius.circular(20),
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
                panelController.isPanelOpen
                    ? panelController.close()
                    : panelController.open();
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
                                text: _formatDuration(estimatedTime),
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
                    _buildSectionHeader('Detail Pengeringan'),
                    _buildDetailRow(
                      'Dimulai Pada',
                      startedAt != null
                          ? DateFormat('HH:mm').format(startedAt!)
                          : 'Belum dimulai',
                    ),
                    _buildDetailRow(
                      'Durasi Terlaksana',
                      _formatElapsedTime(startedAt),
                    ),
                    _buildDetailRow(
                      'Kadar Air Saat Ini',
                      aggregatedMoistureContent > 0
                          ? '${aggregatedMoistureContent.toStringAsFixed(2)}%'
                          : 'Data tidak tersedia',
                    ),
                    _buildDetailRow(
                      'Target Kadar Air',
                      targetMoisture > 0
                          ? '${targetMoisture.toStringAsFixed(1)}%'
                          : 'Data tidak tersedia',
                    ),
                    _buildDetailRow(
                      'Estimasi Selesai',
                      _formatDateTime(estimatedFinishTime),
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
}