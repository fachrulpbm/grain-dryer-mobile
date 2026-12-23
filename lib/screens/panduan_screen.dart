import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:iconify_flutter/iconify_flutter.dart';
import 'package:iconify_flutter/icons/material_symbols.dart'; // <<< TAMBAHAN IMPORT

class PanduanScreen extends StatelessWidget {
  const PanduanScreen({super.key});

  final List<Map<String, dynamic>> panduanItems = const [ // Ubah tipe 'icon'
    {
      'icon': MaterialSymbols.filter_1_outline_rounded, // <<< PERUBAHAN
      'title': 'Langkah 1: Persiapan Gabah',
      'content': 'Pastikan gabah yang akan dikeringkan sudah bersih dari kotoran, debu, dan benda asing lainnya. Letakkan gabah secara merata di dalam wadah Bed Dryer, jangan terlalu tebal agar sirkulasi udara panas optimal.',
    },
    {
      'icon': MaterialSymbols.filter_2_outline_rounded, // <<< PERUBAHAN
      'title': 'Langkah 2: Pengaturan Alat & Aplikasi',
      'content': 'Nyalakan alat Bed Dryer dan pastikan terhubung dengan aplikasi. Pada aplikasi, periksa data sensor awal (suhu gabah, kadar air awal, suhu ruangan) di halaman Beranda. Atur suhu pengeringan yang direkomendasikan pada alat (biasanya antara 40°C - 50°C, tergantung jenis gabah).',
    },
    {
      'icon': MaterialSymbols.filter_3_outline_rounded, // <<< PERUBAHAN
      'title': 'Langkah 3: Mulai & Monitoring',
      'content': 'Tekan tombol "Mulai Pengeringan" pada aplikasi. Aplikasi akan menampilkan estimasi waktu pengeringan berdasarkan data sensor dan model machine learning. Pantau secara berkala data suhu dan kadar air gabah melalui aplikasi. Estimasi waktu dapat berubah sesuai kondisi aktual.',
    },
    {
      'icon': MaterialSymbols.filter_4_outline_rounded, // <<< PERUBAHAN
      'title': 'Langkah 4: Pemeriksaan & Penyelesaian',
      'content': 'Ketika estimasi waktu mendekati selesai atau kadar air target (biasanya sekitar 14%) tercapai di aplikasi, lakukan pemeriksaan manual pada gabah. Pastikan gabah sudah kering merata. Jika sudah, tekan tombol "Stop Pengeringan" di aplikasi dan matikan alat. Biarkan gabah mendingin sebelum disimpan.',
    },
    {
      'icon': MaterialSymbols.lightbulb_outline_rounded, // <<< PERUBAHAN
      'title': 'Tips Tambahan',
      'content': 'Untuk hasil terbaik, lakukan pembalikan gabah secara berkala (jika alat tidak otomatis) agar pengeringan lebih merata. Hindari suhu pengeringan yang terlalu tinggi karena dapat merusak kualitas gabah. Selalu jaga kebersihan alat Bed Dryer.',
    }
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFFFFFFFF),
              Color(0xFFE6F4EA),
              Color(0xFFE6F0FA),
              Color(0xFFFFFDE7),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 25, vertical: 20),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Panduan Penggunaan',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 22,
                      color: Color(0xFF1E3A8A),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.only(
                            top: 0,
                            left: 15,
                            right: 15,
                            bottom: 80),
                  itemCount: panduanItems.length,
                  itemBuilder: (context, index) {
                    final item = panduanItems[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 15),
                      elevation: 2.5,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                      color: Colors.white,
                      child: Padding(
                        padding: const EdgeInsets.all(20.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Iconify(item['icon'] as String, color: const Color(0xFF1E3A8A), size: 28), // <<< PERUBAHAN (cast to String)
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    item['title']!,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 18,
                                      color: Color(0xFF1E3A8A),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              item['content']!,
                              style: const TextStyle(
                                fontWeight: FontWeight.w400,
                                fontSize: 15,
                                color: Color(0xFF333333),
                                height: 1.6,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ).animate().fadeIn(duration: 500.ms, delay: (150 * index).ms).slideY(begin: 0.1, duration: 400.ms, delay: (150 * index).ms, curve: Curves.easeOutCubic);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}