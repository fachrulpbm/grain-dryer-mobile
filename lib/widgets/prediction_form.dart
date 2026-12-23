import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:iconify_flutter/iconify_flutter.dart';
import 'package:iconify_flutter/icons/material_symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config.dart';

class PredictionForm extends StatefulWidget {
  final VoidCallback onCancel;
  final Function(String, double, double, int) onPredict;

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
  int? _grainTypeId;
  String _grainTypeName = '';
  double _grainWeight = 0.0;
  double _targetMoisture = 14.0;
  bool _isLoading = false;
  List<Map<String, dynamic>> _grainTypes = [];
  String? _errorMessage;

  final _targetMoistureFocusNode = FocusNode();
  final _grainWeightFocusNode = FocusNode();
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _fetchGrainTypes();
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

  Future<void> _fetchGrainTypes() async {
    try {
      final response = await http
          .get(Uri.parse('${Config.baseUrl}/api/grain-types'))
          .timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (mounted) {
          setState(() {
            _grainTypes = List<Map<String, dynamic>>.from(data['data']);
            if (_grainTypes.isNotEmpty) {
              _grainTypeId = _grainTypes[0]['grain_type_id'];
              _grainTypeName = _grainTypes[0]['nama_jenis'];
            }
          });
        }
      } else {
        setState(() {
          _errorMessage = 'Gagal memuat jenis gabah';
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Gagal memuat jenis gabah: $e';
      });
    }
  }

  void _ensureVisible() {
    if (_targetMoistureFocusNode.hasFocus || _grainWeightFocusNode.hasFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          final renderObject = context.findRenderObject() as RenderBox?;
          if (renderObject != null && _scrollController.hasClients) {
            final fieldOffset = _targetMoistureFocusNode.hasFocus
                ? _targetMoistureFocusNode.context?.findRenderObject()?.getTransformTo(null).getTranslation()
                : _grainWeightFocusNode.context?.findRenderObject()?.getTransformTo(null).getTranslation();
            if (fieldOffset != null) {
              const buttonHeight = 60.0;
              final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;
              final targetOffset = fieldOffset.y +
                  100.0 -
                  (keyboardHeight > 0 ? keyboardHeight - buttonHeight : 0);
              _scrollController.animateTo(
                targetOffset.clamp(0.0, _scrollController.position.maxScrollExtent),
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
              );
            }
          }
        }
      });
    }
  }

  Future<void> _startPrediction() async {
    if (!_formKey.currentState!.validate() || _isLoading) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    int retryCount = 0;
    const maxRetries = 2;

    while (retryCount <= maxRetries) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final selectedDryerId = prefs.getInt('selected_dryer_id');
        final token = prefs.getString('auth_token');
        final response = await http.post(
              Uri.parse('${Config.baseUrl}/api/prediction/start'),
              headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
              },
              body: jsonEncode({
                'grain_type_id': _grainTypeId,
                'berat_gabah_awal': _grainWeight,
                'kadar_air_target': _targetMoisture,
                'dryer_id': selectedDryerId,
              }),
            )
            .timeout(const Duration(seconds: 5));

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          final processId = data['process_id'] as int?; // Pastikan tipe integer
          if (processId != null && mounted) {
            widget.onPredict(
              _grainTypeName,
              _grainWeight,
              _targetMoisture,
              processId,
            );
          } else {
            setState(() {
              _errorMessage = 'Invalid response from server: process_id not found';
            });
          }
          break;
        } else {
          final data = jsonDecode(response.body);
          setState(() {
            _errorMessage = data['error'] ?? 'Gagal memulai prediksi';
          });
          break;
        }
      } catch (e) {
        retryCount++;
        if (retryCount > maxRetries) {
          setState(() {
            _errorMessage = 'Gagal memulai prediksi: $e';
          });
        }
        await Future.delayed(const Duration(seconds: 1));
      }
    }

    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('prediction_form_container'),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
      ),
      child: Stack(
        children: [
          SingleChildScrollView(
            key: const ValueKey('prediction_form_scroll'),
            controller: _scrollController,
            physics: const ClampingScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Form(
              key: _formKey,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 70),
                    const Text(
                      'Jenis Gabah',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1E3A8A),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _grainTypes.isEmpty && _errorMessage == null
                        ? const Center(child: CircularProgressIndicator())
                        : DropdownButtonFormField<int>(
                            initialValue: _grainTypeId,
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
                              errorBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(color: Colors.red),
                              ),
                              focusedErrorBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(color: Colors.red),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 15,
                                vertical: 10,
                              ),
                            ),
                            items: _grainTypes.map((type) {
                              return DropdownMenuItem<int>(
                                value: type['grain_type_id'],
                                child: Text(type['nama_jenis']),
                              );
                            }).toList(),
                            onChanged: (int? newValue) {
                              setState(() {
                                _grainTypeId = newValue;
                                _grainTypeName = _grainTypes.firstWhere(
                                    (type) =>
                                        type['grain_type_id'] == newValue)['nama_jenis'];
                              });
                            },
                            validator: (value) {
                              if (value == null) {
                                return 'Pilih jenis gabah';
                              }
                              return null;
                            },
                          ),
                    const SizedBox(height: 15),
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
                        errorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Colors.red),
                        ),
                        focusedErrorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Colors.red),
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
                        setState(() {
                          _grainWeight = double.tryParse(value) ?? 0.0;
                        });
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Masukkan bobot gabah';
                        }
                        double? parsedValue = double.tryParse(value);
                        if (parsedValue == null || parsedValue < 100) {
                          return 'Bobot minimal 100 kg';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 15),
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
                        errorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Colors.red),
                        ),
                        focusedErrorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Colors.red),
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
                        setState(() {
                          _targetMoisture = double.tryParse(value) ?? 14.0;
                        });
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Masukkan target kadar air';
                        }
                        double? parsedValue = double.tryParse(value);
                        if (parsedValue == null || parsedValue <= 0 || parsedValue > 100) {
                          return 'Kadar air harus antara 0-100%';
                        }
                        return null;
                      },
                    ),
                    if (_errorMessage != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        _errorMessage!,
                        style: const TextStyle(color: Colors.red, fontSize: 12),
                      ),
                    ],
                    const SizedBox(height: 30),
                    SizedBox(
                      width: double.infinity,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: _isLoading ? null : _startPrediction,
                          splashColor: Colors.white.withOpacity(0.4),
                          highlightColor: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                          child: Ink(
                            decoration: BoxDecoration(
                              color: _isLoading ? Colors.grey : const Color(0xFF1E3A8A),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                  horizontal: 20,
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (_isLoading)
                                      const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          valueColor: AlwaysStoppedAnimation(Colors.white),
                                        ),
                                      ),
                                    if (_isLoading) const SizedBox(width: 10),
                                    Text(
                                      _isLoading ? 'Memproses...' : 'Simpan dan Mulai',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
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
                    SizedBox(
                        height: MediaQuery.of(context).viewInsets.bottom + 20),
                  ],
                ),
              ),
            ),
          ),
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