import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconify_flutter/iconify_flutter.dart';
import 'package:iconify_flutter/icons/mdi.dart';
import '../services/api_service.dart';

class ProcessDetailScreen extends StatefulWidget {
  final int processId;

  const ProcessDetailScreen({super.key, required this.processId});

  @override
  State<ProcessDetailScreen> createState() => _ProcessDetailScreenState();
}

class _ProcessDetailScreenState extends State<ProcessDetailScreen> {
  Map<String, dynamic>? _processData;
  List<dynamic> _sensorData = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  String? _errorMessage;
  int _currentPage = 1;
  int _lastPage = 1;
  int _perPage = 10;
  Map<int, bool> _expandedCards = {};
  bool _isAscending = false; // Default descending

  @override
  void initState() {
    super.initState();
    _fetchProcessDetails();
  }

  Map<String, dynamic>? _safeDecode(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
      return null;
    } catch (_) {
      return null;
    }
  }

  String _serverMessage(int statusCode, String body, {String fallback = 'Gagal memuat detail'}) {
    final data = _safeDecode(body);
    final msg = (data?['message'] ?? data?['error'] ?? '').toString().trim();
    if (msg.isNotEmpty) return msg;
    if (statusCode == 401) return 'Sesi berakhir. Silakan login kembali.';
    if (statusCode == 403) return 'Akses ditolak. Proses ini tidak milik bed dryer Anda.';
    return '$fallback: $statusCode';
  }

  Future<void> _fetchProcessDetails({int page = 1}) async {
    if (page == 1) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
        _sensorData = [];
        _expandedCards = {};
      });
    } else {
      setState(() => _isLoadingMore = true);
    }

    try {
      final path = '/api/drying-process/${widget.processId}?page=$page&per_page=$_perPage&sort_order=${_isAscending ? 'asc' : 'desc'}';
      final response = await ApiService.authorizedGet(path);

      final statusCode = response.statusCode;
      final data = _safeDecode(response.body);

      if (statusCode == 200) {
        if (data?['success'] == true) {
          setState(() {
            _processData = data!['data'] as Map<String, dynamic>;
            if (page == 1) {
              _sensorData = _processData!['sensor_data'] as List<dynamic>;
            } else {
              final newData = _processData!['sensor_data'] as List<dynamic>;
              final existingIntervals = _sensorData.map((e) => e['interval']).toSet();
              _sensorData.addAll(newData.where((item) => !existingIntervals.contains(item['interval'])));
            }

            if (data['pagination'] != null) {
              _currentPage = int.parse(data['pagination']['current_page'].toString());
              _lastPage = int.parse(data['pagination']['last_page'].toString());
              _perPage = int.parse(data['pagination']['per_page'].toString());
            }
            _isLoading = false;
            _isLoadingMore = false;
          });
        } else {
          setState(() {
            _errorMessage = _serverMessage(statusCode, response.body);
            _isLoading = false;
            _isLoadingMore = false;
          });
        }
      } else {
        setState(() {
          _errorMessage = _serverMessage(statusCode, response.body);
          _isLoading = false;
          _isLoadingMore = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Gagal memuat detail: $e';
        _isLoading = false;
        _isLoadingMore = false;
      });
    }
  }

  void _toggleSortOrder() {
    setState(() {
      _isAscending = !_isAscending;
      _currentPage = 1;
      _fetchProcessDetails(page: 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;
    final double paddingHorizontal = screenWidth * 0.05;
    double cardTitleFontSize = 16;
    double cardSubFontSize = 14;

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFFFFFFF), Color(0xFFE6F4EA), Color(0xFFE6F0FA), Color(0xFFFFFDE7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(kToolbarHeight),
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFFFFFFFF), Color(0xFFE6F4EA), Color(0xFFE6F0FA), Color(0xFFFFFDE7)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: AppBar(
              title: Text(
                'Detail Pengeringan',
                style: GoogleFonts.montserrat(fontWeight: FontWeight.w700, fontSize: 18, color: Colors.white),
              ),
              backgroundColor: const Color(0xFF1E3A8A),
              elevation: 0,
              iconTheme: const IconThemeData(color: Colors.white),
            ),
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _errorMessage != null
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(_errorMessage!, style: const TextStyle(color: Color(0xFF1E3A8A), fontSize: 16), textAlign: TextAlign.center),
                        const SizedBox(height: 20),
                        ElevatedButton(
                          onPressed: () => _fetchProcessDetails(),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1E3A8A),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: const Text('Coba Lagi', style: TextStyle(color: Colors.white)),
                        ),
                      ],
                    ),
                  )
                : _processData == null
                    ? const Center(
                        child: Text('Tidak ada data proses', style: TextStyle(color: Color(0xFF1E3A8A), fontSize: 16)),
                      )
                    : RefreshIndicator(
                        onRefresh: () => _fetchProcessDetails(page: 1),
                        color: const Color(0xFF1E3A8A),
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.symmetric(horizontal: paddingHorizontal, vertical: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Jenis Gabah: ${_processData!['grain_type']}',
                                style: GoogleFonts.montserrat(fontSize: 18, fontWeight: FontWeight.w600, color: const Color(0xFF1E3A8A)),
                              ),
                              const SizedBox(height: 20),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('Data Sensor',
                                      style: GoogleFonts.montserrat(fontSize: 16, fontWeight: FontWeight.w600, color: const Color(0xFF333333))),
                                  IconButton(
                                    icon: Iconify(_isAscending ? Mdi.sort_ascending : Mdi.sort_descending, size: 24, color: const Color(0xFF1E3A8A)),
                                    onPressed: _toggleSortOrder,
                                    tooltip: _isAscending ? 'Urutkan Descending' : 'Urutkan Ascending',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              _buildSensorDataCards(cardTitleFontSize, cardSubFontSize),
                              const SizedBox(height: 20),
                              if (_currentPage < _lastPage)
                                Center(
                                  child: _isLoadingMore
                                      ? const CircularProgressIndicator()
                                      : ElevatedButton(
                                          onPressed: () => _fetchProcessDetails(page: _currentPage + 1),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: const Color(0xFF1E3A8A),
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                          ),
                                          child: const Text('Muat Lebih Banyak', style: TextStyle(color: Colors.white)),
                                        ),
                                ),
                            ],
                          ),
                        ),
                      ),
      ),
    );
  }

  Widget _buildSensorDataCards(double cardTitleFontSize, double cardSubFontSize) {
    if (_sensorData.isEmpty) {
      return const Text('Tidak ada data sensor', style: TextStyle(color: Color(0xFF1E3A8A), fontSize: 14));
    }

    return Column(
      children: _sensorData.map((interval) {
        final map = Map<String, dynamic>.from(interval as Map);
        bool isExpanded = _expandedCards[map['interval']] ?? false;
        return Padding(
          padding: const EdgeInsets.only(bottom: 15),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              splashColor: const Color(0xFF1E3A8A).withOpacity(0.2),
              highlightColor: const Color(0xFF1E3A8A).withOpacity(0.1),
              borderRadius: BorderRadius.circular(15),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
                decoration: BoxDecoration(
                  color: const Color(0xFF1E3A8A).withOpacity(0.05),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: const Color(0xFF1E3A8A).withOpacity(0.1), width: 1),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 5, offset: const Offset(0, 3))],
                ),
                child: Ink(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        Expanded(
                          child: Text(
                            'Interval ke-${map['interval']}',
                            style: GoogleFonts.montserrat(fontWeight: FontWeight.w700, fontSize: cardTitleFontSize, color: const Color(0xFF1E3A8A)),
                          ),
                        ),
                        InkWell(
                          onTap: () => setState(() => _expandedCards[map['interval']] = !isExpanded),
                          splashColor: const Color(0xFF1E3A8A).withOpacity(0.2),
                          highlightColor: const Color(0xFF1E3A8A).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                          child: const Padding(
                            padding: EdgeInsets.all(4.0),
                            child: Iconify(Mdi.chevron_right, size: 22, color: Color(0xFF999999)),
                          ),
                        ),
                      ]),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Iconify(Mdi.water_percent, size: cardSubFontSize * 1.2, color: const Color(0xFF333333).withOpacity(0.7)),
                          const SizedBox(width: 8),
                          Text(
                            'Kadar Air (rata-rata): ${map['average_grain_moisture'] != null ? "${map['average_grain_moisture']}%" : "N/A"}',
                            style: GoogleFonts.montserrat(fontSize: cardSubFontSize, color: const Color(0xFF333333), fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                      AnimatedCrossFade(
                        firstChild: const SizedBox.shrink(),
                        secondChild: Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildMiniDetailRow(icon: Mdi.calendar_clock, label: 'Timestamp', value: map['timestamp'] ?? 'N/A', fontSize: cardSubFontSize),
                              const SizedBox(height: 10),
                              ...(map['data'] as Map<String, dynamic>).entries.map((device) {
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      device.key,
                                      style: GoogleFonts.montserrat(fontSize: cardSubFontSize * 1.1, fontWeight: FontWeight.w600, color: const Color(0xFF1E3A8A)),
                                    ),
                                    const SizedBox(height: 5),
                                    ...device.value.entries.map<Widget>((kv) {
                                      final k = kv.key as String;
                                      final v = kv.value;
                                      String label;
                                      String value;
                                      switch (k) {
                                        case 'burning_temperature':
                                          label = 'Suhu Pembakaran';
                                          value = '$v °C';
                                          break;
                                        case 'room_temperature':
                                          label = 'Suhu Ruangan';
                                          value = '$v °C';
                                          break;
                                        case 'grain_moisture':
                                          label = 'Kadar Air Gabah';
                                          value = '$v %';
                                          break;
                                        case 'grain_temperature':
                                          label = 'Suhu Gabah';
                                          value = '$v °C';
                                          break;
                                        case 'weight':
                                          label = 'Bobot';
                                          value = '$v kg';
                                          break;
                                        case 'stirrer_status':
                                          label = 'Status Pengaduk';
                                          value = (v == true) ? 'Aktif' : 'Nonaktif';
                                          break;
                                        default:
                                          return const SizedBox.shrink();
                                      }
                                      return _buildMiniDetailRow(icon: Mdi.circle_small, label: label, value: value, fontSize: cardSubFontSize);
                                    }).toList(),
                                    const SizedBox(height: 10),
                                  ],
                                );
                              }),
                            ],
                          ),
                        ),
                        crossFadeState: isExpanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
                        duration: const Duration(milliseconds: 200),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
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
        Iconify(icon, size: fontSize * 1.2, color: const Color(0xFF333333).withOpacity(0.7)),
        const SizedBox(width: 8),
        Text('$label: ', style: GoogleFonts.montserrat(fontSize: fontSize, color: const Color(0xFF333333), fontWeight: FontWeight.w500)),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: GoogleFonts.montserrat(fontSize: fontSize, color: const Color(0xFF1E3A8A), fontWeight: FontWeight.w600),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ),
      ],
    );
  }
}
