import 'package:flutter/material.dart';
import 'package:iconify_flutter/iconify_flutter.dart';
import 'package:iconify_flutter/icons/material_symbols.dart';

class SensorInfoCard extends StatefulWidget {
  final String icon;
  final String title;
  final String value;
  final String type;
  final Duration delay;
  final VoidCallback onTap;

  const SensorInfoCard({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.type,
    required this.delay,
    required this.onTap,
  });

  @override
  _SensorInfoCardState createState() => _SensorInfoCardState();
}

class _SensorInfoCardState extends State<SensorInfoCard> with SingleTickerProviderStateMixin {
  AnimationController? _rotationController;

  @override
  void initState() {
    super.initState();
    // Inisialisasi AnimationController tanpa memulai animasi
    if (widget.type == 'stirrerStatus') {
      _rotationController = AnimationController(
        duration: const Duration(seconds: 2),
        vsync: this,
      );
      // Mulai animasi hanya jika status Aktif
      if (widget.value == 'Aktif') {
        _rotationController!.repeat();
      }
    }
  }

  @override
  void didUpdateWidget(SensorInfoCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.type == 'stirrerStatus' && widget.value != oldWidget.value) {
      if (widget.value == 'Aktif') {
        _rotationController?.repeat();
      } else {
        _rotationController?.stop();
      }
    }
  }

  @override
  void dispose() {
    _rotationController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    double sensorTitleFontSize = 14;
    double sensorValueFontSize = 13;
    double subFontSize = 14;

    Widget iconWidget = Iconify(
      widget.icon,
      size: 24,
      color: const Color(0xFF1E3A8A),
    );

    if (widget.type == 'stirrerStatus' && widget.value == 'Aktif') {
      iconWidget = RotationTransition(
        turns: _rotationController!,
        child: iconWidget,
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          splashColor: const Color(0xFF1E3A8A).withOpacity(0.2),
          highlightColor: const Color(0xFF1E3A8A).withOpacity(0.1),
          borderRadius: BorderRadius.circular(20),
          child: Ink(
            decoration: BoxDecoration(
              color: const Color(0xFF1E3A8A).withOpacity(0.05),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFF1E3A8A).withOpacity(0.1),
                width: 1,
              ),
            ),
            child: Container(
              padding: EdgeInsets.all(subFontSize * 1.0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  iconWidget,
                  const SizedBox(width: 15),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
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
                          widget.value,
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
    );
  }
}