import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter/services.dart';
import 'package:iconify_flutter/iconify_flutter.dart';
import 'package:iconify_flutter/icons/material_symbols.dart';
import 'package:iconify_flutter/icons/mdi.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';
import 'process_detail_screen.dart';
import 'validation_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen>
    with WidgetsBindingObserver {
  static const _prefsKeySelectedDryer = 'selected_dryer_id';
  static const _prefsKeySelectedDryerName = 'selected_dryer_name';
  static const _prefsKeySelectedWarehouse = 'selected_dryer_warehouse';

  int? _selectedDryerId;
  String? _selectedDryerName;
  String? _selectedWarehouseName;
  List<Map<String, dynamic>> _dryingHistory = [];
  List<Map<String, dynamic>> _filteredHistory = [];
  bool _isSearching = false;
  bool _isLoading = true;
  String? _errorMessage;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final Map<int, bool> _expandedCards = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    Future.microtask(() async {
      final prefs = await SharedPreferences.getInstance();
      setState(() {
        _selectedDryerId = prefs.getInt(_prefsKeySelectedDryer);
        _selectedDryerName = prefs.getString(_prefsKeySelectedDryerName);
        _selectedWarehouseName = prefs.getString(_prefsKeySelectedWarehouse);
      });
      await _fetchHistory();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isSearching && !(ModalRoute.of(context)?.isCurrent ?? false)) {
      _resetSearchState();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      if (_isSearching) _resetSearchState();
    }
  }

  void _resetSearchState() {
    if (!mounted) return;
    setState(() {
      _isSearching = false;
      _searchController.clear();
      _filterHistory('');
    });
    _searchFocusNode.unfocus();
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

  String _serverMessage(int statusCode, String body,
      {String fallback = 'Gagal memuat riwayat'}) {
    final data = _safeDecode(body);
    final msg = (data?['message'] ?? data?['error'] ?? '').toString().trim();
    if (msg.isNotEmpty) return msg;
    if (statusCode == 401) return 'Sesi berakhir. Silakan login kembali.';
    if (statusCode == 403) {
      return 'Akses ditolak. Bed dryer tidak dimiliki akun ini.';
    }
    return '$fallback: $statusCode';
  }

  Future<void> _onRefresh() async {
    // reload pilihan Bed Dryer dari SharedPreferences
    final prefs = await SharedPreferences.getInstance();

    if (!mounted) return;
    setState(() {
      _selectedDryerId = prefs.getInt(_prefsKeySelectedDryer);
      _selectedDryerName = prefs.getString(_prefsKeySelectedDryerName);
      _selectedWarehouseName = prefs.getString(_prefsKeySelectedWarehouse);
      _errorMessage = null; // bersihkan error lama saat refresh
    });

    // ambil riwayat terbaru sesuai pilihan terkini
    await _fetchHistory();
  }

  Future<void> _fetchHistory() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final query =
          _selectedDryerId != null ? '?dryer_id=$_selectedDryerId' : '';
      final response =
          await ApiService.authorizedGet('/api/drying-history$query');

      final statusCode = response.statusCode;
      final data = _safeDecode(response.body);

      if (statusCode == 200) {
        if (data?['success'] == true) {
          final raw = (data?['data'] ?? []) as List<dynamic>;
          setState(() {
            _dryingHistory = raw
                .map<Map<String, dynamic>>(
                    (e) => Map<String, dynamic>.from(e as Map))
                .toList();
            _filteredHistory = _dryingHistory;
            _isLoading = false;
          });
        } else {
          setState(() {
            _errorMessage = _serverMessage(statusCode, response.body);
            _isLoading = false;
          });
        }
      } else {
        setState(() {
          _errorMessage = _serverMessage(statusCode, response.body);
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Gagal memuat riwayat: $e';
        _isLoading = false;
      });
    }
  }

  void _filterHistory(String query) {
    if (query.isEmpty) {
      setState(() => _filteredHistory = _dryingHistory);
      return;
    }

    setState(() {
      _filteredHistory = _dryingHistory
          .map((group) {
            final entries = (group['entries'] as List).where((entry) {
              final e = entry as Map<String, dynamic>;
              final q = query.toLowerCase();
              return (e['grainType'] ?? '')
                      .toString()
                      .toLowerCase()
                      .contains(q) ||
                  (e['status'] ?? '').toString().toLowerCase().contains(q) ||
                  (e['location'] ?? '').toString().toLowerCase().contains(q) ||
                  (e['notes'] ?? '').toString().toLowerCase().contains(q);
            }).toList();

            if (entries.isNotEmpty) {
              return {'date': group['date'], 'entries': entries};
            }
            return null;
          })
          .whereType<Map<String, dynamic>>()
          .toList();
    });
  }

  void _showEndDateDialog(String endDate) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Selesai Pada Tanggal:',
                  style: GoogleFonts.montserrat(
                      fontSize: 16,
                      color: const Color(0xFF1E3A8A),
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Text(endDate,
                  style: GoogleFonts.montserrat(
                      fontSize: 16,
                      color: const Color(0xFF1E3A8A),
                      fontWeight: FontWeight.w600)),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Tutup',
                  style: GoogleFonts.montserrat(
                      color: const Color(0xFF1E3A8A),
                      fontWeight: FontWeight.w600)),
            ),
          ],
        );
      },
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

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;
    final double paddingHorizontal = screenWidth * 0.05;
    double titleFontSize = 22;
    double cardTitleFontSize = 16;
    double cardSubFontSize = 14;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0xFF1E3A8A),
        statusBarIconBrightness: Brightness.light,
      ),
      child: Container(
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
              Padding(
                padding: EdgeInsets.symmetric(
                    horizontal: paddingHorizontal, vertical: 20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: kToolbarHeight),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    transitionBuilder: (child, animation) =>
                        FadeTransition(opacity: animation, child: child),
                    child: _isSearching
                        ? Row(
                            key: const ValueKey('search_bar_row'),
                            children: [
                              Expanded(
                                child: SearchBar(
                                  controller: _searchController,
                                  focusNode: _searchFocusNode,
                                  hintText: 'Cari riwayat...',
                                  padding: const WidgetStatePropertyAll<
                                      EdgeInsets>(
                                    EdgeInsets.symmetric(horizontal: 16.0),
                                  ),
                                  onSubmitted: (q) {
                                    _filterHistory(q);
                                    _searchFocusNode.unfocus();
                                  },
                                  onChanged: (q) {
                                    if (q.isEmpty) _filterHistory(q);
                                  },
                                  leading: const Iconify(
                                    MaterialSymbols.search_rounded,
                                    size: 20,
                                    color: Color(0xFF1E3A8A),
                                  ),
                                  trailing: [
                                    InkWell(
                                      borderRadius: BorderRadius.circular(20),
                                      splashColor: const Color(0xFF1E3A8A)
                                          .withOpacity(0.2),
                                      highlightColor: const Color(0xFF1E3A8A)
                                          .withOpacity(0.1),
                                      onTap: _resetSearchState,
                                      child: const Padding(
                                        padding: EdgeInsets.all(8.0),
                                        child: Iconify(
                                          MaterialSymbols.close_rounded,
                                          size: 20,
                                          color: Color(0xFF1E3A8A),
                                        ),
                                      ),
                                    ),
                                  ],
                                  backgroundColor: WidgetStatePropertyAll(
                                      Colors.white.withOpacity(0.8)),
                                  elevation:
                                      const WidgetStatePropertyAll(1.0),
                                  shadowColor: WidgetStatePropertyAll(
                                      Colors.black.withOpacity(0.1)),
                                  constraints: const BoxConstraints(
                                      minHeight: kToolbarHeight),
                                ),
                              ),
                            ],
                          )
                        : Column(
                            key: const ValueKey('title_and_icon_row'),
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Riwayat',
                                    style: TextStyle(
                                      fontSize: titleFontSize,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF1E3A8A),
                                    ),
                                  ),
                                  InkWell(
                                    onTap: () {
                                      setState(() => _isSearching = true);
                                      _searchFocusNode.requestFocus();
                                    },
                                    borderRadius: BorderRadius.circular(20),
                                    splashColor: const Color(0xFF1E3A8A)
                                        .withOpacity(0.2),
                                    highlightColor: const Color(0xFF1E3A8A)
                                        .withOpacity(0.1),
                                    child: const Padding(
                                      padding: EdgeInsets.all(8.0),
                                      child: Iconify(
                                        MaterialSymbols.search_rounded,
                                        size: 26,
                                        color: Color(0xFF1E3A8A),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              if ((_selectedDryerName != null &&
                                      _selectedDryerName!.isNotEmpty) ||
                                  (_selectedWarehouseName != null &&
                                      _selectedWarehouseName!.isNotEmpty))
                                Opacity(
                                  opacity: 0.9,
                                  child: Text(
                                    [
                                      if (_selectedDryerName != null &&
                                          _selectedDryerName!.isNotEmpty)
                                        _selectedDryerName!,
                                      if (_selectedWarehouseName != null &&
                                          _selectedWarehouseName!.isNotEmpty)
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
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _onRefresh,
                  color: const Color(0xFF1E3A8A),
                  child: _isLoading
                      ? _alwaysScrollable(const CircularProgressIndicator())
                      : _errorMessage != null
                          ? _alwaysScrollable(
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _errorMessage!,
                                    style: const TextStyle(
                                        color: Color(0xFF1E3A8A), fontSize: 16),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 20),
                                  ElevatedButton(
                                    onPressed: _fetchHistory,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF1E3A8A),
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(10)),
                                    ),
                                    child: const Text('Coba Lagi',
                                        style: TextStyle(color: Colors.white)),
                                  ),
                                ],
                              ),
                            )
                          : _filteredHistory.isEmpty
                              ? _alwaysScrollable(const Text(
                                  'Tidak ada riwayat pengeringan',
                                  style: TextStyle(
                                      color: Color(0xFF1E3A8A), fontSize: 16),
                                ))
                              : ListView.builder(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  padding: EdgeInsets.only(
                                    left: paddingHorizontal,
                                    right: paddingHorizontal,
                                    bottom: 80,
                                  ),
                                  itemCount: _filteredHistory.length,
                                  itemBuilder: (context, index) {
                                    final group = _filteredHistory[index];
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 15),
                                          child: Text(
                                            group['date'],
                                            style: TextStyle(
                                              fontSize: cardSubFontSize,
                                              fontWeight: FontWeight.w600,
                                              color: const Color(0xFF333333),
                                            ),
                                          ).animate().fadeIn(
                                              duration: 300.ms,
                                              delay: (index * 50).ms),
                                        ),
                                        ...((group['entries'] as List)
                                            .map<Widget>((entry) {
                                          final e = Map<String, dynamic>.from(
                                              entry as Map);
                                          return HistoryCard(
                                            entry: e,
                                            cardTitleFontSize:
                                                cardTitleFontSize,
                                            cardSubFontSize: cardSubFontSize,
                                            isExpanded: _expandedCards[
                                                    e['process_id']] ??
                                                false,
                                            onToggleExpand: () {
                                              setState(() {
                                                _expandedCards[
                                                        e['process_id']] =
                                                    !(_expandedCards[
                                                            e['process_id']] ??
                                                        false);
                                              });
                                            },
                                            onValidate: () async {
                                              final result =
                                                  await Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (context) =>
                                                      ValidationScreen(
                                                    processId: e['process_id'],
                                                    initialWeight: double.tryParse(
                                                            (e['initialWeight'] ??
                                                                    '')
                                                                .toString()) ??
                                                        0.0,
                                                  ),
                                                ),
                                              );
                                              if (result == true) {
                                                _fetchHistory();
                                              }
                                            },
                                            showEndDateDialog:
                                                _showEndDateDialog,
                                          )
                                              .animate()
                                              .fadeIn(
                                                  duration: 400.ms,
                                                  delay: (index * 100 + 150).ms)
                                              .slideX(
                                                  begin: -0.05,
                                                  duration: 400.ms,
                                                  delay: (index * 100 + 150).ms,
                                                  curve: Curves.easeOutCubic);
                                        })),
                                      ],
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
}

class HistoryCard extends StatelessWidget {
  final Map<String, dynamic> entry;
  final double cardTitleFontSize;
  final double cardSubFontSize;
  final bool isExpanded;
  final VoidCallback onToggleExpand;
  final VoidCallback onValidate;
  final Function(String) showEndDateDialog;

  const HistoryCard({
    super.key,
    required this.entry,
    required this.cardTitleFontSize,
    required this.cardSubFontSize,
    required this.isExpanded,
    required this.onToggleExpand,
    required this.onValidate,
    required this.showEndDateDialog,
  });

  bool _hasFinalWeight(dynamic v) {
    if (v == null) return false;
    final s = v.toString().trim();
    if (s.isEmpty || s.toLowerCase() == 'n/a') return false;
    return double.tryParse(s) != null; // hanya true kalau angka valid
  }

  @override
  Widget build(BuildContext context) {
    final isDifferentDate =
        entry['endDate'] != 'N/A' && entry['endDate'] != entry['startDate'];
    String endTimeDisplay =
        entry['endTime'] == 'N/A' ? 'N/A' : entry['endTime'];
    if (isDifferentDate) endTimeDisplay += ' +1h';

    // === PATOKAN VALIDASI: HANYA dari finalWeight ===
    final isValidated = _hasFinalWeight(entry['finalWeight']);

    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (context) =>
                      ProcessDetailScreen(processId: entry['process_id'])),
            );
          },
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
                  Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Iconify(MaterialSymbols.spa_rounded,
                                  size: cardTitleFontSize * 1.2,
                                  color: const Color(0xFF1E3A8A)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  entry['grainType'],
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
                        Row(
                          children: [
                            if (isValidated) ...[
                              const Iconify(
                                  MaterialSymbols.check_circle_rounded,
                                  size: 18,
                                  color: Colors.green),
                            ] else ...[
                              InkWell(
                                onTap: onValidate,
                                borderRadius: BorderRadius.circular(20),
                                splashColor:
                                    const Color(0xFF1E3A8A).withOpacity(0.2),
                                highlightColor:
                                    const Color(0xFF1E3A8A).withOpacity(0.1),
                                child: Padding(
                                  padding: const EdgeInsets.all(4.0),
                                  child: Text('Lengkapi',
                                      style: GoogleFonts.montserrat(
                                        fontSize: cardSubFontSize * 0.9,
                                        color: const Color(0xFF1E3A8A),
                                        fontWeight: FontWeight.w600,
                                      )),
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            InkWell(
                              onTap: onToggleExpand,
                              splashColor:
                                  const Color(0xFF1E3A8A).withOpacity(0.2),
                              highlightColor:
                                  const Color(0xFF1E3A8A).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(20),
                              child: Padding(
                                padding: const EdgeInsets.all(4.0),
                                child: AnimatedRotation(
                                  duration: const Duration(milliseconds: 300),
                                  turns: isExpanded ? 0.25 : 0,
                                  child: const Iconify(
                                      MaterialSymbols.chevron_right_rounded,
                                      size: 22,
                                      color: Color(0xFF999999)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ]),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Iconify(Mdi.clock_time_four_outline,
                          size: cardSubFontSize * 1.2,
                          color: const Color(0xFF333333).withOpacity(0.7)),
                      const SizedBox(width: 8),
                      RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: "Mulai: ",
                              style: GoogleFonts.montserrat(
                                  fontSize: cardSubFontSize * 0.9,
                                  color: const Color(0xFF333333),
                                  fontWeight: FontWeight.w500),
                            ),
                            TextSpan(
                              text: entry['startTime'],
                              style: GoogleFonts.montserrat(
                                  fontSize: cardSubFontSize,
                                  color: const Color(0xFF333333),
                                  fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text('|',
                          style: TextStyle(
                              color: Color(0xFF999999), fontSize: 14)),
                      const SizedBox(width: 8),
                      Iconify(Mdi.clock_time_four_outline,
                          size: cardSubFontSize * 1.2,
                          color: const Color(0xFF333333).withOpacity(0.7)),
                      const SizedBox(width: 8),
                      Flexible(
                        child: GestureDetector(
                          onTap: isDifferentDate && entry['endDate'] != 'N/A'
                              ? () => showEndDateDialog(entry['endDate'])
                              : null,
                          child: RichText(
                            overflow: TextOverflow.ellipsis,
                            text: TextSpan(
                              children: [
                                TextSpan(
                                  text: "Selesai: ",
                                  style: GoogleFonts.montserrat(
                                      fontSize: cardSubFontSize * 0.9,
                                      color: const Color(0xFF333333),
                                      fontWeight: FontWeight.w500),
                                ),
                                TextSpan(
                                  text: endTimeDisplay,
                                  style: GoogleFonts.montserrat(
                                    fontSize: cardSubFontSize,
                                    color: isDifferentDate &&
                                            entry['endDate'] != 'N/A'
                                        ? const Color(0xFF1E3A8A)
                                        : const Color(0xFF333333),
                                    fontWeight: FontWeight.w500,
                                    decoration: isDifferentDate &&
                                            entry['endDate'] != 'N/A'
                                        ? TextDecoration.underline
                                        : null,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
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
                          _buildMiniDetailRow(
                              icon: Mdi.calendar_start,
                              label: 'Tanggal Mulai',
                              value: entry['startDate'],
                              fontSize: cardSubFontSize),
                          const SizedBox(height: 5),
                          _buildMiniDetailRow(
                              icon: Mdi.calendar_end,
                              label: 'Tanggal Selesai',
                              value: entry['endDate'],
                              fontSize: cardSubFontSize),
                          const SizedBox(height: 5),
                          _buildMiniDetailRow(
                            icon: Mdi.weight_kilogram,
                            label: 'Massa Awal',
                            value: entry['initialWeight'] == null
                                ? 'N/A'
                                : '${_formatNumber(entry['initialWeight'])} kg',
                            fontSize: cardSubFontSize,
                          ),
                          const SizedBox(height: 5),
                          _buildMiniDetailRow(
                            icon: Mdi.weight_kilogram,
                            label: 'Massa Akhir',
                            value: entry['finalWeight'] == null
                                ? 'N/A'
                                : '${_formatNumber(entry['finalWeight'])} kg',
                            fontSize: cardSubFontSize,
                          ),
                          const SizedBox(height: 5),
                          _buildMiniDetailRow(
                              icon: Mdi.timer_outline,
                              label: 'Estimasi Durasi',
                              value: entry['estimatedDuration'],
                              fontSize: cardSubFontSize),
                          const SizedBox(height: 5),
                          _buildMiniDetailRow(
                              icon: Mdi.timer_sand,
                              label: 'Durasi Terlaksana',
                              value: entry['executedDuration'],
                              fontSize: cardSubFontSize),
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

  String _formatNumber(dynamic number) {
    if (number == null) return 'N/A';
    try {
      String numStr = number.toString().replaceAll(RegExp(r'[^\d]'), '');
      int parsedNum = int.parse(numStr);
      return parsedNum.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.');
    } catch (_) {
      return number.toString();
    }
  }

  Widget _buildMiniDetailRow({
    required String icon,
    required String label,
    required String value,
    required double fontSize,
  }) {
    return Row(
      children: [
        Iconify(icon,
            size: fontSize * 1.2,
            color: const Color(0xFF333333).withOpacity(0.7)),
        const SizedBox(width: 8),
        Text('$label: ',
            style: GoogleFonts.montserrat(
                fontSize: fontSize,
                color: const Color(0xFF333333),
                fontWeight: FontWeight.w500)),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: GoogleFonts.montserrat(
                fontSize: fontSize,
                color: const Color(0xFF1E3A8A),
                fontWeight: FontWeight.w600),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ),
      ],
    );
  }
}
