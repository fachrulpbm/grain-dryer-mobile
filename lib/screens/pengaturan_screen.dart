import 'package:flutter/material.dart';
import 'package:iconify_flutter/iconify_flutter.dart';
import 'package:iconify_flutter/icons/material_symbols.dart';
import 'dart:convert';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'iot_config_screen.dart';
import '../services/api_service.dart';

class PengaturanScreen extends StatefulWidget {
  const PengaturanScreen({super.key});

  @override
  State<PengaturanScreen> createState() => _PengaturanScreenState();
}

class _PengaturanScreenState extends State<PengaturanScreen> {
  static const _prefsKeySelectedDryer = 'selected_dryer_id';
  static const _prefsKeySelectedDryerName = 'selected_dryer_name';
  static const _prefsKeySelectedWarehouse = 'selected_dryer_warehouse';

  List<Map<String, dynamic>> _devices = [];
  bool _isLoading = true;
  String? _errorMessage;
  final Map<int, bool> _expandedCards = {};

  // track item sedang dihapus -> disable button
  final Set<int> _deletingIds = {};

  int? _selectedDryerId;
  String? _selectedDryerName;
  String? _selectedWarehouseName;

  @override
  void initState() {
    super.initState();
    _initAndFetch();
  }

  Future<void> _initAndFetch() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      _selectedDryerId = prefs.getInt(_prefsKeySelectedDryer);
      _selectedDryerName = prefs.getString(_prefsKeySelectedDryerName);
      _selectedWarehouseName = prefs.getString(_prefsKeySelectedWarehouse);
      await _fetchDevices();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat preferensi: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _fetchDevices() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final params = <String, String>{};
      if (_selectedDryerId != null) {
        params['dryer_id'] = _selectedDryerId.toString();
      }
      final response =
          await ApiService.authorizedGet('/api/sensor-devices', params: params);

      if (!mounted) return;

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>?;

        if (data != null &&
            data['status'] == 'success' &&
            data['data'] is List) {
          setState(() {
            _devices = (data['data'] as List)
                .map((item) => {
                      'device_id': item['device_id'],
                      'device_name': item['device_name'],
                      'address': item['address'],
                      'location': item['location'],
                      'status': item['status'] == true || item['status'] == 1,
                      'created_at': (item['created_at'] ?? '').toString(),
                      'updated_at': (item['updated_at'] ?? '').toString(),
                    })
                .cast<Map<String, dynamic>>()
                .toList();
            _isLoading = false;
          });
        } else {
          setState(() {
            _errorMessage =
                (data?['message'] ?? 'Data perangkat tidak ditemukan')
                    .toString();
            _isLoading = false;
          });
        }
      } else if (response.statusCode == 401) {
        setState(() {
          _errorMessage = 'Sesi berakhir. Silakan login kembali.';
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMessage =
              'Gagal memuat daftar perangkat: ${response.statusCode}';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _onRefresh() async {
    final prefs = await SharedPreferences.getInstance();
    _selectedDryerId = prefs.getInt(_prefsKeySelectedDryer);
    _selectedDryerName = prefs.getString(_prefsKeySelectedDryerName);
    _selectedWarehouseName = prefs.getString(_prefsKeySelectedWarehouse);
    await _fetchDevices();
  }

  void _handleMenuItemTap(BuildContext context, String title) {
    if (title == 'Keluar Akun') {
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: const Text('Konfirmasi Keluar'),
            content: const Text('Apakah Anda yakin ingin keluar dari akun?'),
            actions: <Widget>[
              TextButton(
                child: const Text('Batal',
                    style: TextStyle(color: Color(0xFF999999))),
                onPressed: () => Navigator.of(context).pop(),
              ),
              TextButton(
                child: const Text('Keluar',
                    style: TextStyle(color: Color(0xFFFF4D4D))),
                onPressed: () {
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Anda telah keluar.'),
                      duration: Duration(seconds: 2),
                      backgroundColor: Color(0xFF1E3A8A),
                    ),
                  );
                },
              ),
            ],
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          );
        },
      );
    } else if (title == 'Konfigurasi Alat IoT') {
      Navigator.push(context,
              MaterialPageRoute(builder: (context) => const IoTConfigScreen()))
          .then((_) => _onRefresh());
    }
  }

  Future<void> _confirmAndDeleteDevice(Map<String, dynamic> device) async {
    final deviceId = device['device_id'] as int?;
    if (deviceId == null) return;

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(30), // ← radius 30px
        ),
        title: const Text('Hapus Perangkat?'),
        content: const Text(
            'Anda yakin ingin menghapus perangkat ini?'), // ← teks ringkas
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child:
                const Text('Batal', style: TextStyle(color: Color(0xFF999999))),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child:
                const Text('Hapus', style: TextStyle(color: Color(0xFFFF4D4D))),
          ),
        ],
      ),
    );

    if (ok != true) return;

    setState(() => _deletingIds.add(deviceId));
    try {
      final resp = await ApiService.authorizedPost(
        '/api/sensor-devices/$deviceId/reset-delete',
        body: {}, // ← ini kuncinya
      );

      if (!mounted) return;

      if (resp.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Perangkat direset & dihapus.'),
              backgroundColor: Color(0xFF1E3A8A)),
        );
        await _fetchDevices();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Gagal menghapus perangkat: ${resp.statusCode}'),
              backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _deletingIds.remove(deviceId));
    }
  }

  Widget _buildDeviceCard({
    required Map<String, dynamic> device,
    required double cardTitleFontSize,
    required double cardSubFontSize,
  }) {
    final int deviceId = device['device_id'] as int;
    final bool isExpanded = _expandedCards[deviceId] ?? false;
    final bool isDeleting = _deletingIds.contains(deviceId);

    return Padding(
      padding: const EdgeInsets.only(bottom: 15, left: 20, right: 20),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {},
          splashColor: const Color(0xFF1E3A8A).withOpacity(0.2),
          highlightColor: const Color(0xFF1E3A8A).withOpacity(0.1),
          borderRadius: BorderRadius.circular(15),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            decoration: BoxDecoration(
              color: const Color(0xFF1E3A8A).withOpacity(0.05),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                  color: const Color(0xFF1E3A8A).withOpacity(0.1), width: 1),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withOpacity(0.03),
                    blurRadius: 5,
                    offset: const Offset(0, 3))
              ],
            ),
            child: Ink(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header row (title + expand)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Iconify(
                              MaterialSymbols.device_hub_rounded,
                              size: cardTitleFontSize * 1.2,
                              color: const Color(0xFF1E3A8A),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                device['device_name'] ?? '-',
                                style: GoogleFonts.montserrat(
                                  fontWeight: FontWeight.w700,
                                  fontSize: cardTitleFontSize,
                                  color: const Color(0xFF1E3A8A),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: () {
                          setState(() {
                            _expandedCards[deviceId] = !isExpanded;
                          });
                        },
                        splashColor: const Color(0xFF1E3A8A).withOpacity(0.2),
                        highlightColor:
                            const Color(0xFF1E3A8A).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                        child: const Padding(
                          padding: EdgeInsets.all(4.0),
                          child: Iconify(
                            MaterialSymbols.chevron_right_rounded,
                            size: 22,
                            color: Color(0xFF999999),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  // Status
                  Row(
                    children: [
                      Iconify(
                        MaterialSymbols.check_circle,
                        size: cardSubFontSize * 1.2,
                        color: const Color(0xFF333333).withOpacity(0.7),
                      ),
                      const SizedBox(width: 8),
                      RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: "Status: ",
                              style: GoogleFonts.montserrat(
                                fontSize: cardSubFontSize * 0.9,
                                color: const Color(0xFF333333),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            TextSpan(
                              text: (device['status'] == true)
                                  ? 'Aktif'
                                  : 'Nonaktif',
                              style: GoogleFonts.montserrat(
                                fontSize: cardSubFontSize,
                                color: const Color(0xFF333333),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  // Detail collapsible
                  AnimatedCrossFade(
                    firstChild: const SizedBox.shrink(),
                    secondChild: Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildMiniDetailRow(
                            icon: MaterialSymbols.location_on,
                            label: 'Lokasi',
                            value: (device['location'] ?? '').toString(),
                            fontSize: cardSubFontSize,
                          ),
                          const SizedBox(height: 5),
                          _buildMiniDetailRow(
                            icon: MaterialSymbols.calendar_month,
                            label: 'Ditambahkan',
                            value: (device['created_at'] ?? '-').toString(),
                            fontSize: cardSubFontSize,
                          ),
                          const SizedBox(height: 12),

                          // Tombol Hapus Perangkat
                          Align(
                            alignment: Alignment.centerRight,
                            child: ElevatedButton.icon(
                              onPressed: isDeleting
                                  ? null
                                  : () => _confirmAndDeleteDevice(device),
                              icon: isDeleting
                                  ? const SizedBox(
                                      height: 14,
                                      width: 14,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Icon(Icons.delete_outline,
                                      size: 18), // ← ikon lebih kecil
                              label: Text(
                                isDeleting ? 'Menghapus…' : 'Hapus',
                                style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight:
                                        FontWeight.w600), // ← font lebih kecil
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isDeleting
                                    ? Colors.grey
                                    : const Color(0xFFFF4D4D),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 12), // ← lebih kecil
                                minimumSize: const Size(
                                    0, 0), // ← hilangkan min width default
                                tapTargetSize: MaterialTapTargetSize
                                    .shrinkWrap, // ← kompak
                                visualDensity: const VisualDensity(
                                    horizontal: -2, vertical: -2), // ← kompak
                                shape:
                                    const StadiumBorder(), // ← lebih bulat (pill/oval)
                                elevation: 0,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    crossFadeState: isExpanded
                        ? CrossFadeState.showSecond
                        : CrossFadeState.showFirst,
                    duration: const Duration(milliseconds: 200),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMiniDetailRow({
    required String icon,
    required String label,
    required String value,
    required double fontSize,
  }) {
    return Row(
      children: [
        Iconify(
          icon,
          size: fontSize * 1.2,
          color: const Color(0xFF333333).withOpacity(0.7),
        ),
        const SizedBox(width: 8),
        RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: "$label: ",
                style: GoogleFonts.montserrat(
                  fontSize: fontSize * 0.9,
                  color: const Color(0xFF333333),
                  fontWeight: FontWeight.w500,
                ),
              ),
              TextSpan(
                text: value,
                style: GoogleFonts.montserrat(
                  fontSize: fontSize,
                  color: const Color(0xFF333333),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    const double cardTitleFontSize = 16;
    const double cardSubFontSize = 14;

    final hasHeaderInfo =
        (_selectedDryerName != null && _selectedDryerName!.trim().isNotEmpty) ||
            (_selectedWarehouseName != null &&
                _selectedWarehouseName!.trim().isNotEmpty);

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFFFFFFFF),
              Color(0xFFE6F4EA),
              Color(0xFFE6F0FA),
              Color(0xFFFFFDE7)
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 22.0, vertical: 20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title + add
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Daftar Perangkat',
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 22,
                              color: Color(0xFF1E3A8A)),
                        ),
                        IconButton(
                          icon: const Iconify(MaterialSymbols.add_rounded,
                              size: 28, color: Color(0xFF1E3A8A)),
                          onPressed: () => _handleMenuItemTap(
                              context, 'Konfigurasi Alat IoT'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (hasHeaderInfo)
                      Opacity(
                        opacity: 0.9,
                        child: Text(
                          [
                            if (_selectedDryerName != null &&
                                _selectedDryerName!.trim().isNotEmpty)
                              _selectedDryerName!,
                            if (_selectedWarehouseName != null &&
                                _selectedWarehouseName!.trim().isNotEmpty)
                              _selectedWarehouseName!,
                          ].join('   •   '),
                          style: GoogleFonts.montserrat(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF1E3A8A),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                ),
              ),

              // Body
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _onRefresh,
                  color: const Color(0xFF1E3A8A),
                  child: _isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : (_errorMessage != null)
                          ? _alwaysScrollable(
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(_errorMessage!,
                                      style: const TextStyle(
                                          color: Colors.red, fontSize: 16),
                                      textAlign: TextAlign.center),
                                  const SizedBox(height: 20),
                                  ElevatedButton(
                                    onPressed: _initAndFetch,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF1E3A8A),
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(10)),
                                    ),
                                    child: const Text('Muat Ulang'),
                                  ),
                                ],
                              ),
                            )
                          : (_devices.isEmpty)
                              ? _alwaysScrollable(const Text(
                                  'Tidak ada perangkat untuk bed dryer ini.',
                                  style: TextStyle(
                                      color: Color(0xFF1E3A8A), fontSize: 16),
                                ))
                              : ListView.builder(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  padding: const EdgeInsets.only(
                                      top: 0, left: 0, right: 0, bottom: 80),
                                  itemCount: _devices.length,
                                  itemBuilder: (context, index) {
                                    return _buildDeviceCard(
                                      device: _devices[index],
                                      cardTitleFontSize: cardTitleFontSize,
                                      cardSubFontSize: cardSubFontSize,
                                    );
                                  },
                                ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _alwaysScrollable(Widget child) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class DeviceDetailScreen extends StatelessWidget {
  final int deviceId;
  const DeviceDetailScreen({super.key, required this.deviceId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Detail Perangkat $deviceId'),
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
      ),
      body: Center(child: Text('Detail untuk Perangkat ID: $deviceId')),
    );
  }
}
