import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconify_flutter/iconify_flutter.dart';
import 'package:iconify_flutter/icons/material_symbols.dart';
import '../services/api_service.dart';

class ValidationScreen extends StatefulWidget {
  final int processId;
  final double initialWeight;

  const ValidationScreen({
    super.key,
    required this.processId,
    required this.initialWeight,
  });

  @override
  State<ValidationScreen> createState() => _ValidationScreenState();
}

class _ValidationScreenState extends State<ValidationScreen> {
  final TextEditingController _finalWeightController = TextEditingController();
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _finalWeightController.dispose();
    super.dispose();
  }

  Future<void> _submitValidation() async {
    final finalWeight = double.tryParse(_finalWeightController.text.trim());
    if (finalWeight == null || finalWeight <= 0 || finalWeight >= widget.initialWeight) {
      setState(() {
        _errorMessage = 'Bobot akhir harus > 0 dan < ${widget.initialWeight} kg';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final resp = await ApiService.authorizedPost(
        '/api/drying-process/validate',
        body: {
          'process_id': widget.processId,
          'berat_gabah_akhir': finalWeight,
        },
      );

      final status = resp.statusCode;
      final data = jsonDecode(resp.body);

      if (status == 200 && data['success'] == true) {
        if (mounted) Navigator.pop(context, true);
      } else {
        setState(() {
          _errorMessage = data['message'] ?? 'Gagal';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Gagal: $e';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;
    final double paddingHorizontal = screenWidth * 0.05;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFFFFFFF), Color(0xFFE6F4EA), Color(0xFFE6F0FA), Color(0xFFFFFDE7)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: paddingHorizontal, vertical: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Lengkapi Pengeringan',
                      style: GoogleFonts.montserrat(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1E3A8A),
                      ),
                    ),
                    InkWell(
                      onTap: () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(20),
                      splashColor: const Color(0xFF1E3A8A).withOpacity(0.2),
                      highlightColor: const Color(0xFF1E3A8A).withOpacity(0.1),
                      child: const Padding(
                        padding: EdgeInsets.all(8.0),
                        child: Iconify(
                          MaterialSymbols.close_rounded,
                          size: 26,
                          color: Color(0xFF1E3A8A),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),
                Text(
                  'Masukkan bobot gabah akhir (kg):',
                  style: GoogleFonts.montserrat(
                    fontSize: 16,
                    color: const Color(0xFF333333),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 10),

                TextField(
                  controller: _finalWeightController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                  ],
                  decoration: InputDecoration(
                    hintText: 'Masukkan bobot (kg)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    filled: true,
                    fillColor: Colors.white.withOpacity(0.8),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                  style: GoogleFonts.montserrat(fontSize: 14, color: const Color(0xFF333333)),
                ),

                if (_errorMessage != null) ...[
                  const SizedBox(height: 20),
                  Text(
                    _errorMessage!,
                    style: GoogleFonts.montserrat(color: Colors.red, fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                ],

                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _submitValidation,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1E3A8A),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 15),
                    ),
                    child: _isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : Text(
                            'Simpan',
                            style: GoogleFonts.montserrat(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
