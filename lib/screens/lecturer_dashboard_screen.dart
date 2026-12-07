import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'profile_screen.dart';

class LecturerDashboardScreen extends StatefulWidget {
  final String lecturerName;

  const LecturerDashboardScreen({super.key, required this.lecturerName});

  @override
  State<LecturerDashboardScreen> createState() => _LecturerDashboardScreenState();
}

class _LecturerDashboardScreenState extends State<LecturerDashboardScreen> {
  static const List<String> _courses = [
    'MOBILE PROGRAMMING',
    'NUMERICAL METHODS',
    'DATA STRUCTURE PRACTICUM',
    'FILSAFAT ILMU',
    'COMPUTER SYSTEM',
    'COMPUTER SYSTEM PRACTICUM',
    'TEOSOFI',
    'STATISTICS',
    'STUDI FIQIH',
    'DATA STRUCTURE',
    'BAHASA INGGRIS UMUM',
  ];

  String _selectedCourse = _courses.first;
  DateTime _selectedDate = DateTime.now();

  String get _dateKey =>
      '${_selectedDate.year.toString().padLeft(4, '0')}'
      '${_selectedDate.month.toString().padLeft(2, '0')}'
      '${_selectedDate.day.toString().padLeft(2, '0')}';

  Future<void> _signOut() async {
    await FirebaseAuth.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final db = FirebaseFirestore.instance;
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        title: const Text('Dashboard Dosen'),
        backgroundColor: const Color(0xFF2457C5),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Detail akun',
            icon: const Icon(Icons.person_outline),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProfileScreen()),
            ),
          ),
          IconButton(tooltip: 'Keluar', icon: const Icon(Icons.logout), onPressed: _signOut),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF2457C5), Color(0xFF4D82F0)]),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Selamat datang, dosen', style: TextStyle(color: Colors.white70)),
              const SizedBox(height: 6),
              Text(widget.lecturerName, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('Pantau kehadiran mahasiswa berdasarkan mata kuliah dan tanggal.', style: TextStyle(color: Colors.white)),
            ]),
          ),
          const SizedBox(height: 20),
          const Text('Pilih mata kuliah', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: _selectedCourse,
            isExpanded: true,
            decoration: const InputDecoration(border: OutlineInputBorder(), filled: true, fillColor: Colors.white),
            items: _courses.map((c) => DropdownMenuItem(value: c, child: Text(c, overflow: TextOverflow.ellipsis))).toList(),
            onChanged: (value) { if (value != null) setState(() => _selectedCourse = value); },
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () async {
              final chosen = await showDatePicker(
                context: context,
                initialDate: _selectedDate,
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
              );
              if (chosen != null) setState(() => _selectedDate = chosen);
            },
            icon: const Icon(Icons.calendar_month),
            label: Text('Tanggal: ${_selectedDate.day.toString().padLeft(2, '0')}/${_selectedDate.month.toString().padLeft(2, '0')}/${_selectedDate.year}'),
          ),
          const SizedBox(height: 16),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: db.collection('users').snapshots(),
            builder: (context, studentsSnapshot) {
              if (studentsSnapshot.hasError) return _error('Gagal memuat mahasiswa: ${studentsSnapshot.error}');
              if (!studentsSnapshot.hasData) return const Center(child: CircularProgressIndicator());

              final students = studentsSnapshot.data!.docs.where((doc) {
                final d = doc.data();
                return (d['role'] ?? 'mahasiswa') != 'dosen';
              }).toList();

              return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: db.collection('presensi')
                    .where('mataKuliah', isEqualTo: _selectedCourse)
                    .where('tanggal', isEqualTo: _dateKey)
                    .snapshots(),
                builder: (context, attendanceSnapshot) {
                  if (attendanceSnapshot.hasError) return _error('Gagal memuat presensi: ${attendanceSnapshot.error}');
                  if (!attendanceSnapshot.hasData) return const Center(child: CircularProgressIndicator());

                  final attended = <String, Map<String, dynamic>>{};
                  for (final doc in attendanceSnapshot.data!.docs) {
                    final data = doc.data();
                    final uid = data['uid']?.toString();
                    if (uid != null) attended[uid] = data;
                  }
                  final presentCount = students.where((s) => attended.containsKey(s.id)).length;
                  final absentCount = (students.length - presentCount).clamp(0, students.length);

                  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: _statCard('Sudah hadir', '$presentCount', Colors.green)),
                      const SizedBox(width: 10),
                      Expanded(child: _statCard('Belum hadir', '$absentCount', Colors.red)),
                    ]),
                    const SizedBox(height: 18),
                    Text('Daftar mahasiswa (${students.length})', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    if (students.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(18), child: Text('Belum ada profil mahasiswa di koleksi users.'))),
                    ...students.map((student) {
                      final profile = student.data();
                      final name = (profile['name'] ?? profile['nama'] ?? 'Nama belum diisi').toString();
                      final nim = (profile['nim'] ?? '-').toString();
                      final record = attended[student.id];
                      final isPresent = record != null;
                      final timestamp = record?['waktu'];
                      final time = timestamp is Timestamp
                          ? '${timestamp.toDate().hour.toString().padLeft(2, '0')}:${timestamp.toDate().minute.toString().padLeft(2, '0')}'
                          : 'Waktu tidak tersedia';
                      return Card(
                        color: Colors.white,
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: isPresent ? Colors.green.shade50 : Colors.red.shade50,
                            child: Icon(isPresent ? Icons.check : Icons.person_outline, color: isPresent ? Colors.green : Colors.red),
                          ),
                          title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text('NIM: $nim${isPresent ? '\nPresensi: $time' : ''}'),
                          isThreeLine: isPresent,
                          trailing: Text(isPresent ? 'HADIR' : 'BELUM', style: TextStyle(color: isPresent ? Colors.green : Colors.red, fontWeight: FontWeight.bold, fontSize: 11)),
                        ),
                      );
                    }),
                    const SizedBox(height: 10),
                    const Text('Catatan: daftar mahasiswa diambil dari koleksi users. Pastikan setiap mahasiswa terdaftar di koleksi tersebut.', style: TextStyle(color: Colors.blueGrey, fontSize: 12)),
                  ]);
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _statCard(String title, String value, Color color) => Card(
    color: Colors.white,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: color)),
        Text(title, style: const TextStyle(color: Colors.blueGrey)),
      ]),
    ),
  );

  Widget _error(String message) => Padding(
    padding: const EdgeInsets.all(12),
    child: Text(message, style: const TextStyle(color: Colors.red)),
  );
}
