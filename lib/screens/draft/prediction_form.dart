import 'package:flutter/material.dart';
import 'package:iconify_flutter/iconify_flutter.dart';
import 'package:iconify_flutter/icons/material_symbols.dart';

class PredictionForm extends StatefulWidget {
  final VoidCallback onCancel;
  final Function(String, double, double) onPredict;

  const PredictionForm({
    super.key,
    required this.onCancel,
    required this.onPredict,
  });

  @override
  _PredictionFormState createState() => _PredictionFormState();
}

class _PredictionFormState extends State<PredictionForm> {
  final _formKey = GlobalKey<FormState>();
  String _grainType = 'Padi IR 64'; // Default value
  double _grainWeight = 0.0;
  final double _targetMoisture = 14.0;
  bool _isButtonEnabled = true;

  final List<String> _grainTypes = [
    'Padi IR 64',
    'Padi Ciherang',
    'Padi Inpari 32',
    'Padi Mekongga',
  ];

  // FocusNode dan ScrollController
  final _targetMoistureFocusNode = FocusNode();
  final _grainWeightFocusNode = FocusNode();
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    // Listener untuk FocusNode agar otomatis scroll ke field yang aktif
    _targetMoistureFocusNode.addListener(_ensureVisible);
    _grainWeightFocusNode.addListener(_ensureVisible);
  }

  @override
  void dispose() {
    _targetMoistureFocusNode.dispose();
    _grainWeightFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // Fungsi untuk menggulir ke field yang sedang difokuskan
  void _ensureVisible() {
    if (_targetMoistureFocusNode.hasFocus || _grainWeightFocusNode.hasFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final renderObject = context.findRenderObject() as RenderBox?;
        if (renderObject != null && _scrollController.hasClients) {
          final fieldOffset = _targetMoistureFocusNode.hasFocus
              ? _targetMoistureFocusNode.context
                  ?.findRenderObject()
                  ?.getTransformTo(null)
                  .getTranslation()
              : _grainWeightFocusNode.context
                  ?.findRenderObject()
                  ?.getTransformTo(null)
                  .getTranslation();
          if (fieldOffset != null) {
            const buttonHeight = 60.0; // Tinggi tombol prediksi dan batal
            final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;
            final targetOffset = fieldOffset.y +
                100.0 -
                (keyboardHeight > 0 ? keyboardHeight - buttonHeight : 0);
            _scrollController.animateTo(
              targetOffset.clamp(
                  0.0, _scrollController.position.maxScrollExtent),
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
            );
          }
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
      ),
      child: Stack(
        children: [
          // Konten yang bisa digulir
          SingleChildScrollView(
            controller: _scrollController,
            physics: const ClampingScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Form(
              key: _formKey, // Tambahkan Form widget dengan _formKey
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Padding atas untuk menghindari tumpang tindih dengan header
                    const SizedBox(height: 70),
                    // Jenis Gabah (Dropdown)
                    const Text(
                      'Jenis Gabah',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1E3A8A),
                      ),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: _grainType,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: const Color(0xFF1E3A8A).withOpacity(0.05),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: const Color(0xFF1E3A8A).withOpacity(0.1),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: const Color(0xFF1E3A8A).withOpacity(0.1),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(
                            color: Color(0xFF1E3A8A),
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 15,
                          vertical: 10,
                        ),
                      ),
                      items: _grainTypes.map((String type) {
                        return DropdownMenuItem<String>(
                          value: type,
                          child: Text(type),
                        );
                      }).toList(),
                      onChanged: (String? newValue) {
                        setState(() {
                          _grainType = newValue!;
                        });
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Pilih jenis gabah';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 15),
                    // Bobot Gabah (Input)
                    const Text(
                      'Bobot Gabah (kg)',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1E3A8A),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      focusNode: _grainWeightFocusNode,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: const Color(0xFF1E3A8A).withOpacity(0.05),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: const Color(0xFF1E3A8A).withOpacity(0.1),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: const Color(0xFF1E3A8A).withOpacity(0.1),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(
                            color: Color(0xFF1E3A8A),
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 15,
                          vertical: 10,
                        ),
                        hintText: 'Masukkan bobot gabah (kg)',
                        hintStyle: const TextStyle(
                          color: Color(0xFF999999),
                        ),
                      ),
                      onChanged: (value) {
                        _grainWeight = double.tryParse(value) ?? 0.0;
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Masukkan bobot gabah';
                        }
                        double? parsedValue = double.tryParse(value);
                        if (parsedValue == null || parsedValue <= 0) {
                          return 'Bobot harus lebih dari 0';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 15),
                    // Target Kadar Air (Input)
                    const Text(
                      'Target Kadar Air Gabah (%)',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1E3A8A),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      focusNode: _targetMoistureFocusNode,
                      keyboardType: TextInputType.number,
                      initialValue: '14.0',
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: const Color(0xFF1E3A8A).withOpacity(0.05),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: const Color(0xFF1E3A8A).withOpacity(0.1),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: const Color(0xFF1E3A8A).withOpacity(0.1),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(
                            color: Color(0xFF1E3A8A),
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 15,
                          vertical: 10,
                        ),
                        hintText: 'Masukkan target kadar air (%)',
                        hintStyle: const TextStyle(
                          color: Color(0xFF999999),
                        ),
                      ),
                      onChanged: (value) {
                        _grainWeight = double.tryParse(value) ??
                            0.0; // Perbaikan: Seharusnya _targetMoisture
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Masukkan target kadar air';
                        }
                        double? parsedValue = double.tryParse(value);
                        if (parsedValue == null ||
                            parsedValue <= 0 ||
                            parsedValue > 100) {
                          return 'Kadar air harus antara 0-100%';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 30),
                    // Tombol Prediksi dan Batal
                    SizedBox(
                      width: double.infinity,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () async {
                            if (!_isButtonEnabled) return;
                            setState(() {
                              _isButtonEnabled = false;
                            });
                            await Future.delayed(
                                const Duration(milliseconds: 500));
                            if (_formKey.currentState?.validate() ?? false) {
                              widget.onPredict(
                                _grainType,
                                _grainWeight,
                                _targetMoisture,
                              );
                            }
                            setState(() {
                              _isButtonEnabled = true;
                            });
                          },
                          splashColor: Colors.white.withOpacity(0.4),
                          highlightColor: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                          child: Ink(
                            decoration: BoxDecoration(
                              color: const Color(0xFF1E3A8A),
                              // color: _isButtonEnabled ? const Color(0xFF1E3A8A) : Colors.grey,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                  horizontal: 20,
                                ),
                                child: const Text(
                                  'Mulai Prediksi',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: Colors.white,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),                    SizedBox(
                        height: MediaQuery.of(context).viewInsets.bottom + 20),
                  ],
                ),
              ),
            ),
          ),
          // Header yang fixed
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(
                    child: Row(
                      children: [
                        Iconify(
                          MaterialSymbols.model_training_rounded,
                          size: 24,
                          color: Color(0xFF1E3A8A),
                        ),
                        SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'Prediksi Pengeringan',
                            style: TextStyle(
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
                    onPressed: widget.onCancel,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
