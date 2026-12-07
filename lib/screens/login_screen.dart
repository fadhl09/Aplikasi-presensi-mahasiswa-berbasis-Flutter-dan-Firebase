import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';


class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _nameController = TextEditingController();
  final _nimController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isRegisterMode = false;
  bool _isLoading = false;
  String _selectedRole = 'mahasiswa';

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    final nim = _nimController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      _showMessage('Email dan password wajib diisi.');
      return;
    }
    if (_isRegisterMode && _selectedRole == 'mahasiswa' &&
        (name.isEmpty || nim.isEmpty)) {
      _showMessage('Nama lengkap dan NIM wajib diisi saat mendaftar.');
      return;
    }
    if (_isRegisterMode && password.length < 6) {
      _showMessage('Password minimal 6 karakter.');
      return;
    }

    setState(() => _isLoading = true);
    try {
      UserCredential credential;
      if (_isRegisterMode) {
        credential = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        final user = credential.user!;
        if (_selectedRole == 'mahasiswa') {
          await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
            'uid': user.uid,
            'name': name,
            'nim': nim,
            'email': email,
            'role': 'mahasiswa',
            'createdAt': FieldValue.serverTimestamp(),
          });
          if (!mounted) return;
          _showMessage('Pendaftaran mahasiswa berhasil.');
        } else {
          // Role dosen tidak dibuat dari aplikasi karena Firestore Rules
          // memang melarang client menulis collection roles.
          final newUid = user.uid;
          await FirebaseAuth.instance.signOut();
          if (!mounted) return;
          await showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (dialogContext) => AlertDialog(
              title: const Text('Pendaftaran dosen berhasil'),
              content: SelectableText(
                'Akun berhasil dibuat. Agar bisa masuk sebagai dosen, admin '
                'harus menambahkan dokumen roles/$newUid dengan field role = dosen.\n\n'
                'UID akun dosen:\n$newUid',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Mengerti'),
                ),
              ],
            ),
          );
        }
      } else {
        credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
        final user = credential.user!;
        final db = FirebaseFirestore.instance;
        final roleDoc = await db.collection('roles').doc(user.uid).get();
        final actualRole = (roleDoc.data()?['role'] ?? 'mahasiswa')
            .toString()
            .toLowerCase();

        // Pilihan pada layar login hanya menentukan jenis login yang diminta.
        // Hak dosen tetap diverifikasi dari roles/{uid} di Firestore.
        if (_selectedRole == 'dosen' && actualRole != 'dosen') {
          await FirebaseAuth.instance.signOut();
          _showMessage(
            'Akun ini belum terdaftar sebagai dosen. Hubungi admin untuk mendapatkan akses dosen.',
          );
          return;
        }
        if (_selectedRole == 'mahasiswa' && actualRole == 'dosen') {
          await FirebaseAuth.instance.signOut();
          _showMessage(
            'Akun ini terdaftar sebagai dosen. Silakan pilih Login sebagai Dosen.',
          );
          return;
        }

        final profile = await db.collection('users').doc(user.uid).get();
        if (!profile.exists && actualRole != 'dosen') {
          await FirebaseAuth.instance.signOut();
          _showMessage(
            'Profil mahasiswa belum ditemukan. Silakan daftar akun mahasiswa atau hubungi admin.',
          );
          return;
        }
        // AuthGate membuka dashboard berdasarkan role resmi di Firestore.
      }
    } on FirebaseAuthException catch (e) {
      debugPrint('Firebase Auth Error: ${e.code}');
      debugPrint('Firebase Auth Message: ${e.message}');

      
      if (e.code == 'email-already-in-use') {
        _showMessage('Email sudah terdaftar. Silakan masuk.');
      } else if (e.code == 'weak-password') {
        _showMessage('Password terlalu lemah. Gunakan minimal 6 karakter.');
      } else if (e.code == 'invalid-email') {
        _showMessage('Format email tidak valid.');
      } else if (e.code == 'user-not-found' || e.code == 'wrong-password' ||
          e.code == 'invalid-credential') {
        _showMessage('Email atau password salah.');
      } else {
        _showMessage(e.message ?? 'Autentikasi gagal. Coba lagi.');
      }
    } catch (e) {
      _showMessage('Terjadi kesalahan. Periksa koneksi dan aturan Firestore.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }


  Widget _roleChoice({
    required String title,
    required IconData icon,
    required String role,
  }) {
    final selected = _selectedRole == role;
    return InkWell(
      onTap: _isLoading ? null : () => setState(() => _selectedRole = role),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? Colors.blue.withValues(alpha: 0.08) : Colors.white,
          border: Border.all(
            color: selected ? Colors.blue : Colors.grey.shade300,
            width: selected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Icon(icon, size: 30, color: selected ? Colors.blue : Colors.blueGrey),
            const SizedBox(height: 8),
            Text(title, style: TextStyle(fontWeight: FontWeight.bold, color: selected ? Colors.blue : Colors.black87)),
            const SizedBox(height: 10),
            Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: selected ? Colors.blue : Colors.blueGrey, size: 18),
          ],
        ),
      ),
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nimController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                children: [
                  const Icon(Icons.school_rounded, size: 82, color: Colors.blue),
                  const SizedBox(height: 18),
                  const Text(
                    'Presensi Mahasiswa',
                    style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold),
                  ),
                  if (_isRegisterMode || _selectedRole == 'mahasiswa') ...[
                    const SizedBox(height: 8),
                    Text(
                      _isRegisterMode
                          ? (_selectedRole == 'dosen'
                              ? 'Buat akun dosen'
                              : 'Buat akun dan lengkapi identitas mahasiswa')
                          : 'Login untuk melanjutkan presensi',
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: 28),
                  if (!_isRegisterMode) ...[
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Login sebagai',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _roleChoice(
                            title: 'Mahasiswa',
                            icon: Icons.school_outlined,
                            role: 'mahasiswa',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _roleChoice(
                            title: 'Dosen',
                            icon: Icons.co_present_outlined,
                            role: 'dosen',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                  ],
                  if (_isRegisterMode && _selectedRole == 'mahasiswa') ...[
                    TextField(
                      controller: _nameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Nama Lengkap',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _nimController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'NIM',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.badge_outlined),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _passwordController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Password',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.lock_outline),
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _submit,
                      child: _isLoading
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              _isRegisterMode ? 'DAFTAR' : 'LOGIN',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: _isLoading
                        ? null
                        : () => setState(
                              () => _isRegisterMode = !_isRegisterMode,
                            ),
                    child: Text(
                      _isRegisterMode
                          ? 'Sudah punya akun? Login'
                          : (_selectedRole == 'dosen'
                              ? 'Belum punya akun? Daftar dosen'
                              : 'Belum punya akun? Daftar mahasiswa'),
                    ),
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
