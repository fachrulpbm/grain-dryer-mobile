import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:modal_bottom_sheet/modal_bottom_sheet.dart';
import 'package:iconify_flutter/iconify_flutter.dart';
import 'package:iconify_flutter/icons/material_symbols.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';

import '../services/api_service.dart';

// ======================= MODEL =======================
class AppNotification {
  final String id;
  final String title;
  final String body;
  final DateTime createdAt;
  final String? dryerName;
  final String? processId;

  AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
    this.dryerName,
    this.processId,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: json['id'].toString(),
      title: json['title'] ?? '-',
      body: json['body'] ?? '-',
      createdAt: DateTime.parse(json['created_at']).toLocal(),
      dryerName: json['dryer_name']?.toString(),
      processId: json['process_id']?.toString(),
    );
  }
}

// ================= LOCAL NOTIFICATIONS =================
final FlutterLocalNotificationsPlugin _flnp = FlutterLocalNotificationsPlugin();

const String _androidChannelId = 'high_importance_channel';
const String _androidChannelName = 'High Importance Notifications';
const String _androidChannelDesc = 'Channel untuk notifikasi penting pengeringan gabah';
const String _androidGroupKey   = 'grain_dryer_group'; // untuk pengelompokan/stack

const AndroidNotificationChannel _androidChannel = AndroidNotificationChannel(
  _androidChannelId,
  _androidChannelName,
  description: _androidChannelDesc,
  importance: Importance.high,
);

Future<void> _initLocalNotifications() async {
  const AndroidInitializationSettings androidInit =
      AndroidInitializationSettings('@mipmap/ic_launcher');

  const InitializationSettings initSettings =
      InitializationSettings(android: androidInit);

  await _flnp.initialize(
    initSettings,
    onDidReceiveNotificationResponse: (NotificationResponse resp) {
      // final payload = resp.payload;
      // TODO: navigasi ke detail bila perlu
    },
  );

  await _flnp
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(_androidChannel);
}

void _showLocal({
  required String title,
  required String body,
  Map<String, dynamic>? data,
}) {
  // ID unik supaya semua notif bertumpuk (tidak saling menimpa)
  final uniqueId =
      DateTime.now().microsecondsSinceEpoch.remainder(1 << 31); // aman int32

  _flnp.show(
    uniqueId,
    title,
    body,
    const NotificationDetails(
      android: AndroidNotificationDetails(
        _androidChannelId,
        _androidChannelName,
        channelDescription: _androidChannelDesc,
        importance: Importance.high,
        priority: Priority.high,
        groupKey: _androidGroupKey, // biar digroup di shade Android
        styleInformation: BigTextStyleInformation(''), // expand body otomatis saat panjang
        category: AndroidNotificationCategory.message,
        visibility: NotificationVisibility.public,
      ),
    ),
    payload: jsonEncode(data ?? {}),
  );
}

// ===================== SCREEN ========================
class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  // UI state
  List<AppNotification> _notifications = [];
  bool _loading = true;
  String? _error;

  // Header info opsional
  static const _prefsKeySelectedDryerName = 'selected_dryer_name';
  static const _prefsKeySelectedWarehouse = 'selected_dryer_warehouse';
  String? _selectedDryerName;
  String? _selectedWarehouseName;

  // Polling state
  Timer? _pollTimer;
  static const _pollInterval = Duration(seconds: 15);

  // Tracking berdasarkan WAKTU terakhir yang sudah dinotifikasi
  static const _prefsKeyLastNotifiedAt = 'last_notified_at'; // ISO string
  DateTime _lastNotifiedAt = DateTime.fromMillisecondsSinceEpoch(0).toLocal();

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _selectedDryerName = prefs.getString(_prefsKeySelectedDryerName);
      _selectedWarehouseName = prefs.getString(_prefsKeySelectedWarehouse);

      // Ambil waktu terakhir kita men-trigger local notifications
      final lastAtStr = prefs.getString(_prefsKeyLastNotifiedAt);
      if (lastAtStr != null && lastAtStr.isNotEmpty) {
        _lastNotifiedAt = DateTime.tryParse(lastAtStr)?.toLocal() ?? _lastNotifiedAt;
      }

      // Init notifikasi & izin Android 13+
      await _initLocalNotifications();
      await _ensureNotificationPermissions();

      // Load awal
      await _fetchNotifications(showLocalForNewOnes: true);

      // Mulai polling periodik
      _pollTimer = Timer.periodic(_pollInterval, (_) {
        _fetchNotifications(showLocalForNewOnes: true);
      });
    } catch (e) {
      setState(() {
        _error = 'Gagal inisialisasi notifikasi: $e';
        _loading = false;
      });
    }
  }

  Future<void> _ensureNotificationPermissions() async {
    final status = await Permission.notification.status;
    if (!status.isGranted) {
      await Permission.notification.request();
    }
  }

  Future<void> _fetchNotifications({bool showLocalForNewOnes = false}) async {
    setState(() {
      _loading = _loading && _notifications.isEmpty; // spinner awal saja
      _error = null;
    });

    try {
      final res = await ApiService.authorizedGet('/api/notifications');
      if (res.statusCode == 200) {
        final List data = (jsonDecode(res.body)['data'] as List? ?? []);
        final list = data.map((e) => AppNotification.fromJson(e)).toList();

        // Pastikan urut desc by createdAt
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));

        if (showLocalForNewOnes) {
          await _detectAndNotifyByTime(list);
        }

        setState(() {
          _notifications = list;
          _loading = false;
        });
      } else if (res.statusCode == 401) {
        setState(() {
          _error = 'Sesi berakhir. Silakan login ulang.';
          _loading = false;
        });
      } else {
        setState(() {
          _error = 'Gagal memuat notifikasi: ${res.statusCode}';
          _loading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Gagal memuat notifikasi: $e';
        _loading = false;
      });
    }
  }

  /// Deteksi notifikasi baru berdasarkan CREATED_AT
  /// Tampilkan semua item dengan createdAt > _lastNotifiedAt
  Future<void> _detectAndNotifyByTime(List<AppNotification> latest) async {
    if (latest.isEmpty) return;

    // Ambil hanya yang lebih baru dari waktu terakhir dinotifikasi
    final candidates = latest
        .where((n) => n.createdAt.isAfter(_lastNotifiedAt))
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt)); // notif berurutan dari lama ke baru

    if (candidates.isEmpty) return;

    // Tampilkan semuanya → stack (tiap _showLocal pakai ID unik)
    for (final n in candidates) {
      _showLocal(
        title: n.title,
        body: n.body,
        data: {
          'id': n.id,
          'process_id': n.processId ?? '',
          'dryer_name': n.dryerName ?? '',
          'created_at': n.createdAt.toIso8601String(),
        },
      );
    }

    // Update _lastNotifiedAt jadi waktu paling baru dari batch
    final newest = candidates.last.createdAt;
    _lastNotifiedAt = newest;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKeyLastNotifiedAt, _lastNotifiedAt.toIso8601String());
  }

  Future<void> _onRefresh() async {
    await _fetchNotifications(showLocalForNewOnes: false);
  }

  Future<bool> _deleteNotification(String id, int index) async {
    // Optimistic UI
    final removed = _notifications[index];
    setState(() {
      _notifications.removeAt(index);
    });

    try {
      final res = await ApiService.authorizedDelete('/api/notifications/$id');
      if (res.statusCode == 204 || res.statusCode == 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Notifikasi terhapus'), duration: Duration(seconds: 2)),
          );
        }
        return true;
      } else if (res.statusCode == 404) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Notifikasi tidak ditemukan (404)')),
          );
        }
        return true;
      } else {
        setState(() {
          _notifications.insert(index, removed);
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal menghapus: ${res.statusCode}')),
          );
        }
        return false;
      }
    } catch (e) {
      setState(() {
        _notifications.insert(index, removed);
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menghapus: $e')),
        );
      }
      return false;
    }
  }

  void _showNotificationDetailsModal(AppNotification n) {
    showMaterialModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(topLeft: Radius.circular(20), topRight: Radius.circular(20)),
      ),
      builder: (context) => SingleChildScrollView(
        controller: ModalScrollController.of(context),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(topLeft: Radius.circular(20), topRight: Radius.circular(20)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Expanded(
                  child: Text(
                    n.title,
                    style: GoogleFonts.montserrat(
                      fontWeight: FontWeight.w700,
                      fontSize: 20,
                      color: const Color(0xFF1E3A8A),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Iconify(MaterialSymbols.close_rounded, color: Color(0xFF1E3A8A), size: 26),
                  onPressed: () => Navigator.pop(context),
                ),
              ]),
              const SizedBox(height: 10),
              Text(
                n.body,
                style: GoogleFonts.montserrat(fontSize: 16, color: const Color(0xFF1E3A8A), fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 15),
              Text(
                _formatDate(n.createdAt),
                style: GoogleFonts.montserrat(fontSize: 14, color: Colors.grey, fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime dt) {
    final now = DateTime.now();
    final isToday = dt.year == now.year && dt.month == now.month && dt.day == now.day;
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    if (isToday) return 'Hari ini, $hh:$mm';
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')} $hh:$mm';
  }

  Widget _buildEmptyState(double paddingHorizontal) {
    // Tetap bisa pull-to-refresh meski kosong
    return RefreshIndicator(
      onRefresh: _onRefresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(
          left: paddingHorizontal,
          right: paddingHorizontal,
          top: 100,
          bottom: 120,
        ),
        child: Center(
          child: Column(
            children: [
              const Icon(Icons.notifications_none, size: 56, color: Colors.grey),
              const SizedBox(height: 12),
              Text(
                'Tidak ada notifikasi',
                style: GoogleFonts.montserrat(
                  fontSize: 16,
                  color: const Color(0xFF666666),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Tarik ke bawah untuk menyegarkan',
                style: GoogleFonts.montserrat(
                  fontSize: 13,
                  color: const Color(0xFF9E9E9E),
                ),
              ),
            ],
          ),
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

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFFFFFFF), Color(0xFFE6F4EA), Color(0xFFE6F0FA), Color(0xFFFFFDE7)],
          begin: Alignment.topLeft, end: Alignment.bottomRight,
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: paddingHorizontal, vertical: 20),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Notifikasi',
                    style: GoogleFonts.montserrat(
                        fontSize: titleFontSize,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1E3A8A))),
              ),
            ),
            if (_error != null)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: paddingHorizontal),
                child: Text(_error!, style: GoogleFonts.montserrat(color: Colors.red)),
              ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : (_notifications.isEmpty
                      ? _buildEmptyState(paddingHorizontal)
                      : RefreshIndicator(
                          onRefresh: _onRefresh,
                          child: ListView.builder(
                            padding: EdgeInsets.only(left: paddingHorizontal, right: paddingHorizontal, bottom: 80),
                            itemCount: _notifications.length,
                            itemBuilder: (context, index) {
                              final n = _notifications[index];
                              final iconData = _pickIcon(n.title);
                              final iconColor = _pickColor(n.title);
                              return Dismissible(
                                key: ValueKey(n.id),
                                direction: DismissDirection.endToStart, // geser ke kiri
                                background: Container(
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.symmetric(horizontal: 20),
                                  color: Colors.redAccent,
                                  child: const Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Icon(Icons.delete, color: Colors.white),
                                      SizedBox(width: 8),
                                      Text('Hapus', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                    ],
                                  ),
                                ),
                                confirmDismiss: (dir) async {
                                  return await showDialog<bool>(
                                        context: context,
                                        builder: (ctx) => AlertDialog(
                                          title: const Text('Hapus notifikasi?'),
                                          content: Text(n.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                                          actions: [
                                            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
                                            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Hapus')),
                                          ],
                                        ),
                                      ) ??
                                      false;
                                },
                                onDismissed: (dir) {
                                  _deleteNotification(n.id, index);
                                },
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 15),
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      onTap: () => _showNotificationDetailsModal(n),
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
                                          child: Row(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Iconify(iconData, size: cardTitleFontSize * 1.8, color: iconColor),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      n.title,
                                                      style: GoogleFonts.montserrat(
                                                        fontWeight: FontWeight.w700,
                                                        fontSize: cardTitleFontSize,
                                                        color: const Color(0xFF1E3A8A),
                                                      ),
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                    const SizedBox(height: 8),
                                                    Text(
                                                      n.body,
                                                      style: GoogleFonts.montserrat(
                                                        fontSize: cardSubFontSize,
                                                        color: const Color(0xFF333333),
                                                        fontWeight: FontWeight.w500,
                                                      ),
                                                      maxLines: 2,
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                    const SizedBox(height: 8),
                                                    Text(
                                                      _formatDate(n.createdAt),
                                                      style: GoogleFonts.montserrat(
                                                        fontSize: cardSubFontSize * 0.9,
                                                        color: const Color(0xFF999999),
                                                        fontWeight: FontWeight.w500,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              )
                                  .animate()
                                  .fadeIn(duration: 400.ms, delay: (index * 100 + 150).ms)
                                  .slideX(begin: -0.05, duration: 400.ms, delay: (index * 100 + 150).ms, curve: Curves.easeOutCubic);
                            },
                          ),
                        )),
            ),
          ],
        ),
      ),
    );
  }

  String _pickIcon(String title) {
    final t = title.toLowerCase();
    if (t.contains('kadar air') || t.contains('14%')) {
      return MaterialSymbols.check_circle_outline_rounded;
    }
    if (t.contains('15 menit') || t.contains('5 menit')) {
      return MaterialSymbols.hourglass_empty_rounded;
    }
    if (t.contains('peringatan') || t.contains('warning')) {
      return MaterialSymbols.warning_outline_rounded;
    }
    return MaterialSymbols.notifications_active_rounded;
  }

  Color _pickColor(String title) {
    final t = title.toLowerCase();
    if (t.contains('kadar air') || t.contains('14%')) return const Color(0xFF4CAF50);
    if (t.contains('15 menit') || t.contains('5 menit')) return const Color(0xFF1E3A8A);
    if (t.contains('peringatan') || t.contains('warning')) return const Color(0xFFFFB74D);
    return const Color(0xFF1E3A8A);
  }
}
