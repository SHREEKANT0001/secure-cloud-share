import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:html' as html;

const baseUrl = String.fromEnvironment('BASE_URL', defaultValue: 'http://127.0.0.1:8000');

final storage = const FlutterSecureStorage();

void main() => runApp(const ZKShareApp());

// ── Design Tokens ──────────────────────────────────────────────────────────────

class ZKColors {
  static const bg         = Color(0xFF090C10);
  static const surface    = Color(0xFF0D1117);
  static const surfaceAlt = Color(0xFF161B22);
  static const border     = Color(0xFF21262D);
  static const borderGlow = Color(0xFF00FF88);
  static const accent     = Color(0xFF00FF88);
  static const accentDim  = Color(0xFF00CC6A);
  static const accentFade = Color(0x1A00FF88);
  static const cyan       = Color(0xFF00D4FF);
  static const cyanFade   = Color(0x1A00D4FF);
  static const red        = Color(0xFFFF4444);
  static const redFade    = Color(0x1AFF4444);
  static const textPri    = Color(0xFFE6EDF3);
  static const textSec    = Color(0xFF8B949E);
  static const textDim    = Color(0xFF484F58);
}

class ZKText {
  static const mono = TextStyle(fontFamily: 'monospace');

  static TextStyle label({Color color = ZKColors.textSec, double size = 11}) =>
      TextStyle(fontFamily: 'monospace', fontSize: size, color: color, letterSpacing: 1.5, fontWeight: FontWeight.w500);

  static TextStyle body({Color color = ZKColors.textPri, double size = 14}) =>
      TextStyle(fontFamily: 'monospace', fontSize: size, color: color);

  static TextStyle heading({double size = 18}) =>
      TextStyle(fontFamily: 'monospace', fontSize: size, color: ZKColors.textPri, fontWeight: FontWeight.w700, letterSpacing: -0.5);
}

// ── App Root ───────────────────────────────────────────────────────────────────

class ZKShareApp extends StatelessWidget {
  const ZKShareApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SECURECLOUD',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: ZKColors.bg,
        colorScheme: const ColorScheme.dark(
          surface: ZKColors.surface,
          primary: ZKColors.accent,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: ZKColors.surfaceAlt,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: ZKColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: ZKColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: ZKColors.accent, width: 1.5),
          ),
          labelStyle: ZKText.label(),
          hintStyle: ZKText.body(color: ZKColors.textDim),
        ),
      ),
      home: const AuthPage(),
    );
  }
}

// ── Shared Widgets ─────────────────────────────────────────────────────────────

/// Scanline + grid decorative background
class GridBackground extends StatelessWidget {
  final Widget child;
  const GridBackground({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Radial glow top-right
        Positioned(
          top: -120, right: -80,
          child: Container(
            width: 400, height: 400,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [
                ZKColors.accent.withOpacity(0.07),
                Colors.transparent,
              ]),
            ),
          ),
        ),
        // Radial glow bottom-left
        Positioned(
          bottom: -80, left: -80,
          child: Container(
            width: 300, height: 300,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [
                ZKColors.cyan.withOpacity(0.05),
                Colors.transparent,
              ]),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// A styled input field with prefix icon and monospace label
class ZKTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final bool obscure;
  final IconData prefixIcon;
  final String? hint;

  const ZKTextField({
    super.key,
    required this.controller,
    required this.label,
    required this.prefixIcon,
    this.obscure = false,
    this.hint,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: ZKText.label()),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          obscureText: obscure,
          style: ZKText.body(),
          cursorColor: ZKColors.accent,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(prefixIcon, color: ZKColors.textDim, size: 18),
          ),
        ),
      ],
    );
  }
}

/// Primary action button (accent green)
class ZKPrimaryButton extends StatefulWidget {
  final String label;
  final VoidCallback onPressed;
  final IconData? icon;

  const ZKPrimaryButton({super.key, required this.label, required this.onPressed, this.icon});

  @override
  State<ZKPrimaryButton> createState() => _ZKPrimaryButtonState();
}

class _ZKPrimaryButtonState extends State<ZKPrimaryButton> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          color: _hovering ? ZKColors.accent : ZKColors.accentDim,
          borderRadius: BorderRadius.circular(6),
          boxShadow: _hovering
              ? [BoxShadow(color: ZKColors.accent.withOpacity(0.3), blurRadius: 16, offset: const Offset(0, 4))]
              : [],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onPressed,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.icon != null) ...[
                    Icon(widget.icon, size: 16, color: ZKColors.bg),
                    const SizedBox(width: 8),
                  ],
                  Text(widget.label, style: ZKText.label(color: ZKColors.bg, size: 12)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ghost/secondary button
class ZKGhostButton extends StatefulWidget {
  final String label;
  final VoidCallback onPressed;
  final IconData? icon;
  final Color color;

  const ZKGhostButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.color = ZKColors.textSec,
  });

  @override
  State<ZKGhostButton> createState() => _ZKGhostButtonState();
}

class _ZKGhostButtonState extends State<ZKGhostButton> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          color: _hovering ? widget.color.withOpacity(0.08) : Colors.transparent,
          border: Border.all(color: _hovering ? widget.color.withOpacity(0.5) : ZKColors.border),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onPressed,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.icon != null) ...[
                    Icon(widget.icon, size: 16, color: widget.color),
                    const SizedBox(width: 8),
                  ],
                  Text(widget.label, style: ZKText.label(color: widget.color, size: 12)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A pill-style status badge
class StatusBadge extends StatelessWidget {
  final String label;
  final Color color;
  const StatusBadge({super.key, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        border: Border.all(color: color.withOpacity(0.3)),
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(label, style: ZKText.label(color: color, size: 10)),
        ],
      ),
    );
  }
}

/// Section header with decorative line
class SectionHeader extends StatelessWidget {
  final String label;
  const SectionHeader(this.label, {super.key});

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Text(label, style: ZKText.label(color: ZKColors.textDim)),
      const SizedBox(width: 12),
      Expanded(child: Container(height: 1, color: ZKColors.border)),
    ]);
  }
}

// ── Auth Page ──────────────────────────────────────────────────────────────────

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});
  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> with SingleTickerProviderStateMixin {
  final emailCtrl = TextEditingController();
  final pwCtrl    = TextEditingController();
  late AnimationController _anim;
  late Animation<double> _fadeIn;
  bool _loading = false;
  bool _isRegister = false;

  @override
  void initState() {
    super.initState();
    _anim   = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    _fadeIn = CurvedAnimation(parent: _anim, curve: Curves.easeOut);
    _anim.forward();
    _restoreSession();
  }

  @override
  void dispose() {
    _anim.dispose();
    emailCtrl.dispose();
    pwCtrl.dispose();
    super.dispose();
  }

  Future<void> _restoreSession() async {
    final token = kIsWeb
        ? html.window.localStorage['token']
        : await storage.read(key: 'token');
    if (token != null && token.isNotEmpty && mounted) {
      Navigator.pushReplacement(context, _route(HomePage(token: token)));
    }
  }

  Future<void> _submit() async {
    setState(() => _loading = true);
    if (_isRegister) {
      await _register();
    } else {
      await _login();
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _register() async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/auth/register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': emailCtrl.text.trim(), 'password': pwCtrl.text}),
      );
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body);
        await storage.write(key: 'token', value: body['token']);
        if (kIsWeb) html.window.localStorage['token'] = body['token'];
        if (!mounted) return;
        Navigator.pushReplacement(context, _route(HomePage(token: body['token'])));
      } else {
        _toast('Register failed: ${res.statusCode}', isError: true);
      }
    } catch (e) {
      _toast('Register exception: $e', isError: true);
    }
  }

  Future<void> _login() async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': emailCtrl.text.trim(), 'password': pwCtrl.text}),
      );
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body);
        await storage.write(key: 'token', value: body['token']);
        if (kIsWeb) html.window.localStorage['token'] = body['token'];
        if (!mounted) return;
        Navigator.pushReplacement(context, _route(HomePage(token: body['token'])));
      } else {
        _toast('Login failed: ${res.statusCode}', isError: true);
      }
    } catch (e) {
      _toast('Login exception: $e', isError: true);
    }
  }

  void _toast(String s, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      backgroundColor: isError ? ZKColors.red.withOpacity(0.15) : ZKColors.accent.withOpacity(0.15),
      content: Row(children: [
        Icon(isError ? Icons.error_outline : Icons.check_circle_outline,
            color: isError ? ZKColors.red : ZKColors.accent, size: 16),
        const SizedBox(width: 10),
        Flexible(child: Text(s, style: ZKText.body(color: isError ? ZKColors.red : ZKColors.accent))),
      ]),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(color: (isError ? ZKColors.red : ZKColors.accent).withOpacity(0.3)),
      ),
    ));
  }

  PageRoute _route(Widget page) =>
      PageRouteBuilder(pageBuilder: (_, __, ___) => page, transitionDuration: Duration.zero);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GridBackground(
        child: FadeTransition(
          opacity: _fadeIn,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Logo / Brand
                    Row(children: [
                      Container(
                        width: 36, height: 36,
                        decoration: BoxDecoration(
                          border: Border.all(color: ZKColors.accent, width: 1.5),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(Icons.lock, color: ZKColors.accent, size: 18),
                      ),
                      const SizedBox(width: 12),
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('SECURE CLOUD', style: ZKText.heading(size: 16)),
                        Text('END-TO-END ENCRYPTED', style: ZKText.label(color: ZKColors.accent, size: 9)),
                      ]),
                    ]),
                    const SizedBox(height: 40),

                    // Panel
                    Container(
                      padding: const EdgeInsets.all(28),
                      decoration: BoxDecoration(
                        color: ZKColors.surface,
                        border: Border.all(color: ZKColors.border),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Tab toggle
                          Container(
                            decoration: BoxDecoration(
                              color: ZKColors.surfaceAlt,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            padding: const EdgeInsets.all(3),
                            child: Row(children: [
                              _TabBtn('SIGN IN', !_isRegister, () => setState(() => _isRegister = false)),
                              _TabBtn('REGISTER', _isRegister, () => setState(() => _isRegister = true)),
                            ]),
                          ),
                          const SizedBox(height: 24),

                          ZKTextField(
                            controller: emailCtrl,
                            label: 'EMAIL ADDRESS',
                            hint: 'you@example.com',
                            prefixIcon: Icons.alternate_email,
                          ),
                          const SizedBox(height: 16),
                          ZKTextField(
                            controller: pwCtrl,
                            label: 'PASSWORD',
                            hint: '••••••••••••',
                            prefixIcon: Icons.key_outlined,
                            obscure: true,
                          ),
                          const SizedBox(height: 24),

                          // Submit
                          SizedBox(
                            width: double.infinity,
                            child: _loading
                                ? const Center(child: SizedBox(
                                    width: 20, height: 20,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: ZKColors.accent)))
                                : ZKPrimaryButton(
                                    label: _isRegister ? 'CREATE ACCOUNT' : 'AUTHENTICATE',
                                    icon: _isRegister ? Icons.person_add_outlined : Icons.login,
                                    onPressed: _submit,
                                  ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),
                    // Footer note
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Icon(Icons.shield_outlined, color: ZKColors.textDim, size: 12),
                      const SizedBox(width: 6),
                      Text('AES-256-GCM · Zero-knowledge · Client-side keys',
                          style: ZKText.label(color: ZKColors.textDim, size: 10)),
                    ]),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabBtn extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _TabBtn(this.label, this.active, this.onTap);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: active ? ZKColors.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(4),
            border: active ? Border.all(color: ZKColors.border) : null,
          ),
          alignment: Alignment.center,
          child: Text(label, style: ZKText.label(
              color: active ? ZKColors.accent : ZKColors.textDim, size: 11)),
        ),
      ),
    );
  }
}

// ── Home Page ──────────────────────────────────────────────────────────────────

class HomePage extends StatefulWidget {
  final String token;
  const HomePage({super.key, required this.token});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with SingleTickerProviderStateMixin {
  List<dynamic> files = [];
  final algorithm = AesGcm.with256bits();
  bool _uploading = false;
  bool _loadingFiles = false;
  late AnimationController _anim;

  String get _tok {
    if (kIsWeb) return html.window.localStorage['token'] ?? '';
    return widget.token.isNotEmpty ? widget.token : '';
  }

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 600))..forward();
    _loadFiles();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Future<void> _loadFiles() async {
    if (_tok.isEmpty) { _toast('Please login again.', isError: true); return; }
    setState(() => _loadingFiles = true);
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/files'),
        headers: {'Authorization': 'Bearer $_tok'},
      );
      if (res.statusCode == 200) {
        setState(() => files = jsonDecode(res.body));
      } else {
        _toast('List failed: ${res.statusCode}', isError: true);
      }
    } catch (e) {
      _toast('Error: $e', isError: true);
    } finally {
      if (mounted) setState(() => _loadingFiles = false);
    }
  }

  Future<void> _encryptAndUpload() async {
    if (_tok.isEmpty) { _toast('Please login again.', isError: true); return; }
    final result = await FilePicker.platform.pickFiles(withData: true);
    if (result == null || result.files.isEmpty) return;
    final picked = result.files.first;
    final name = picked.name;
    final bytes = picked.bytes!;

    setState(() => _uploading = true);
    try {
      final secretKey = await algorithm.newSecretKey();
      final nonce = algorithm.newNonce();
      final secretBox = await algorithm.encrypt(bytes, secretKey: secretKey, nonce: nonce);
      final cipherBytes = Uint8List.fromList([...secretBox.cipherText, ...secretBox.mac.bytes]);

      final req = http.MultipartRequest('POST', Uri.parse('$baseUrl/files/upload'));
      req.headers['Authorization'] = 'Bearer $_tok';
      req.fields['filename'] = name;
      req.fields['iv_b64'] = base64Encode(nonce);
      req.files.add(http.MultipartFile.fromBytes('file', cipherBytes, filename: '$name.enc'));

      final streamed = await req.send();
      final res = await http.Response.fromStream(streamed);
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body);
        final fileId = body['file_id'].toString();
        final keyBytes = await secretKey.extractBytes();
        await storage.write(key: 'key_$fileId', value: base64Encode(keyBytes));
        if (kIsWeb) html.window.localStorage['key_$fileId'] = base64Encode(keyBytes);
        await _loadFiles();
        _toast('Encrypted & uploaded: $name');
      } else {
        _toast('Upload failed: ${res.statusCode}', isError: true);
      }
    } catch (e) {
      _toast('Upload error: $e', isError: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _downloadAndDecrypt(String id, String filename) async {
    if (_tok.isEmpty) { _toast('Please login again.', isError: true); return; }
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/files/$id/download'),
        headers: {'Authorization': 'Bearer $_tok'},
      );
      if (res.statusCode != 200) {
        _toast('Download failed: ${res.statusCode}', isError: true);
        return;
      }
      final body = jsonDecode(res.body);
      final iv   = base64Decode(body['iv_b64']);
      final data = base64Decode(body['data_b64']);

      String? keyB64 = await storage.read(key: 'key_$id');
      keyB64 ??= kIsWeb ? html.window.localStorage['key_$id'] : null;
      if (keyB64 == null) { _toast('No local key found for this file.', isError: true); return; }

      final key = SecretKey(base64Decode(keyB64));
      if (data.length < 16) { _toast('Corrupted data', isError: true); return; }
      final ct  = data.sublist(0, data.length - 16);
      final tag = data.sublist(data.length - 16);
      final box = SecretBox(ct, nonce: iv, mac: Mac(tag));
      final plain = await algorithm.decrypt(box, secretKey: key);

      if (kIsWeb) {
        final blob = html.Blob([plain]);
        final url  = html.Url.createObjectUrlFromBlob(blob);
        final a    = html.AnchorElement(href: url)..download = filename;
        a.click();
        html.Url.revokeObjectUrl(url);
        _toast('Decrypted & saved: $filename');
        return;
      }

      final Directory dir = Platform.isMacOS
          ? (await getDownloadsDirectory() ?? await getTemporaryDirectory())
          : await getApplicationDocumentsDirectory();
      final outPath = '${dir.path}/$filename';
      await File(outPath).writeAsBytes(plain);
      _toast('Saved to: $outPath');
    } catch (e) {
      _toast('Decrypt error: $e', isError: true);
    }
  }

  Future<void> _logout() async {
    await storage.delete(key: 'token');
    if (kIsWeb) html.window.localStorage.remove('token');
    if (!mounted) return;
    Navigator.pushReplacement(context,
        PageRouteBuilder(pageBuilder: (_, __, ___) => const AuthPage(), transitionDuration: Duration.zero));
  }

  void _toast(String s, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      backgroundColor: isError ? ZKColors.red.withOpacity(0.15) : ZKColors.accentFade,
      content: Row(children: [
        Icon(isError ? Icons.error_outline : Icons.check_circle_outline,
            color: isError ? ZKColors.red : ZKColors.accent, size: 16),
        const SizedBox(width: 10),
        Flexible(child: Text(s, style: ZKText.body(color: isError ? ZKColors.red : ZKColors.accent))),
      ]),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(color: (isError ? ZKColors.red : ZKColors.accent).withOpacity(0.3)),
      ),
    ));
  }

  String _formatSize(dynamic raw) {
    final int s = (raw is int) ? raw : int.tryParse('$raw') ?? 0;
    if (s < 1024) return '$s B';
    if (s < 1048576) return '${(s / 1024).toStringAsFixed(1)} KB';
    return '${(s / 1048576).toStringAsFixed(1)} MB';
  }

  String _ext(String name) {
    final parts = name.split('.');
    return parts.length > 1 ? parts.last.toUpperCase() : 'FILE';
  }

  Color _extColor(String ext) {
    const map = {
      'PDF': ZKColors.red,
      'JPG': ZKColors.cyan, 'JPEG': ZKColors.cyan, 'PNG': ZKColors.cyan, 'GIF': ZKColors.cyan,
      'MP4': Color(0xFFB57FFF), 'MOV': Color(0xFFB57FFF),
      'ZIP': Color(0xFFFFAA44), 'RAR': Color(0xFFFFAA44),
    };
    return map[ext] ?? ZKColors.accent;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GridBackground(
        child: FadeTransition(
          opacity: CurvedAnimation(parent: _anim, curve: Curves.easeOut),
          child: Column(
            children: [
              // ── Top Bar ──────────────────────────────────────────────────────
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: ZKColors.border)),
                  color: ZKColors.surface,
                ),
                child: Row(
                  children: [
                    // Logo
                    Row(children: [
                      Container(
                        width: 28, height: 28,
                        decoration: BoxDecoration(
                          border: Border.all(color: ZKColors.accent, width: 1.5),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Icon(Icons.lock, color: ZKColors.accent, size: 14),
                      ),
                      const SizedBox(width: 10),
                      Text('SECURE CLOUD', style: ZKText.heading(size: 14)),
                    ]),
                    const SizedBox(width: 16),
                    const StatusBadge(label: 'ENCRYPTED', color: ZKColors.accent),
                    const Spacer(),
                    // Stats
                    _StatChip(label: 'FILES', value: '${files.length}'),
                    const SizedBox(width: 24),
                    // Actions
                    ZKGhostButton(
                      label: 'REFRESH',
                      icon: Icons.refresh,
                      onPressed: _loadFiles,
                    ),
                    const SizedBox(width: 8),
                    ZKGhostButton(
                      label: 'LOGOUT',
                      icon: Icons.logout,
                      onPressed: _logout,
                      color: ZKColors.red,
                    ),
                  ],
                ),
              ),

              // ── Content ──────────────────────────────────────────────────────
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Upload zone
                      _UploadZone(uploading: _uploading, onTap: _encryptAndUpload),
                      const SizedBox(height: 28),

                      // File list header
                      SectionHeader('VAULT // ${files.length} OBJECT${files.length == 1 ? '' : 'S'}'),
                      const SizedBox(height: 16),

                      // File list
                      Expanded(
                        child: _loadingFiles
                            ? const Center(child: CircularProgressIndicator(color: ZKColors.accent, strokeWidth: 2))
                            : files.isEmpty
                                ? _EmptyState()
                                : ListView.separated(
                                    itemCount: files.length,
                                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                                    itemBuilder: (ctx, i) {
                                      final r = files[i];
                                      final ext = _ext(r['filename'] ?? '');
                                      final color = _extColor(ext);
                                      return _FileCard(
                                        filename: r['filename'] ?? 'unknown',
                                        size: _formatSize(r['size']),
                                        date: DateTime.tryParse(r['created_at'] ?? '') ?? DateTime.now(),
                                        ext: ext,
                                        color: color,
                                        onDownload: () => _downloadAndDecrypt('${r['id']}', r['filename']),
                                      );
                                    },
                                  ),
                      ),
                    ],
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

class _StatChip extends StatelessWidget {
  final String label;
  final String value;
  const _StatChip({required this.label, required this.value});
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(value, style: ZKText.body(color: ZKColors.textPri, size: 18)),
        Text(label, style: ZKText.label(color: ZKColors.textDim, size: 9)),
      ],
    );
  }
}

class _UploadZone extends StatefulWidget {
  final bool uploading;
  final VoidCallback onTap;
  const _UploadZone({required this.uploading, required this.onTap});
  @override
  State<_UploadZone> createState() => _UploadZoneState();
}

class _UploadZoneState extends State<_UploadZone> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit:  (_) => setState(() => _hovering = false),
      child: GestureDetector(
        onTap: widget.uploading ? null : widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
          decoration: BoxDecoration(
            color: _hovering ? ZKColors.accentFade : ZKColors.surface,
            border: Border.all(
              color: _hovering ? ZKColors.accent : ZKColors.border,
              width: _hovering ? 1.5 : 1,
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: widget.uploading
              ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const SizedBox(
                    width: 20, height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: ZKColors.accent),
                  ),
                  const SizedBox(width: 14),
                  Text('ENCRYPTING & UPLOADING...', style: ZKText.label(color: ZKColors.accent)),
                ])
              : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.add_circle_outline,
                      color: _hovering ? ZKColors.accent : ZKColors.textDim, size: 22),
                  const SizedBox(width: 12),
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('ENCRYPT & UPLOAD FILE',
                        style: ZKText.label(color: _hovering ? ZKColors.accent : ZKColors.textSec)),
                    const SizedBox(height: 2),
                    Text('AES-256-GCM · key never leaves device',
                        style: ZKText.label(color: ZKColors.textDim, size: 10)),
                  ]),
                ]),
        ),
      ),
    );
  }
}

class _FileCard extends StatefulWidget {
  final String filename;
  final String size;
  final DateTime date;
  final String ext;
  final Color color;
  final VoidCallback onDownload;

  const _FileCard({
    required this.filename,
    required this.size,
    required this.date,
    required this.ext,
    required this.color,
    required this.onDownload,
  });

  @override
  State<_FileCard> createState() => _FileCardState();
}

class _FileCardState extends State<_FileCard> {
  bool _hovering = false;

  String _relativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit:  (_) => setState(() => _hovering = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: _hovering ? ZKColors.surfaceAlt : ZKColors.surface,
          border: Border.all(color: _hovering ? ZKColors.border : ZKColors.border.withOpacity(0.6)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            // Ext badge
            Container(
              width: 40, height: 40,
              decoration: BoxDecoration(
                color: widget.color.withOpacity(0.1),
                border: Border.all(color: widget.color.withOpacity(0.25)),
                borderRadius: BorderRadius.circular(6),
              ),
              alignment: Alignment.center,
              child: Text(widget.ext.length > 4 ? widget.ext.substring(0, 4) : widget.ext,
                  style: ZKText.label(color: widget.color, size: 9)),
            ),
            const SizedBox(width: 14),

            // Name + meta
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(widget.filename,
                    style: ZKText.body(color: ZKColors.textPri),
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 3),
                Row(children: [
                  Text(widget.size, style: ZKText.label(color: ZKColors.textDim, size: 10)),
                  const SizedBox(width: 10),
                  Container(width: 3, height: 3,
                      decoration: const BoxDecoration(color: ZKColors.textDim, shape: BoxShape.circle)),
                  const SizedBox(width: 10),
                  Text(_relativeTime(widget.date), style: ZKText.label(color: ZKColors.textDim, size: 10)),
                  const SizedBox(width: 10),
                  Container(width: 3, height: 3,
                      decoration: const BoxDecoration(color: ZKColors.textDim, shape: BoxShape.circle)),
                  const SizedBox(width: 10),
                  const StatusBadge(label: 'AES-256', color: ZKColors.accent),
                ]),
              ]),
            ),

            // Download button
            const SizedBox(width: 12),
            AnimatedOpacity(
              opacity: _hovering ? 1 : 0.6,
              duration: const Duration(milliseconds: 150),
              child: Tooltip(
                message: 'Decrypt & Download',
                child: GestureDetector(
                  onTap: widget.onDownload,
                  child: Container(
                    width: 36, height: 36,
                    decoration: BoxDecoration(
                      color: _hovering ? ZKColors.accent.withOpacity(0.12) : Colors.transparent,
                      border: Border.all(
                          color: _hovering ? ZKColors.accent.withOpacity(0.4) : ZKColors.border),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Icon(Icons.download_outlined,
                        color: _hovering ? ZKColors.accent : ZKColors.textSec, size: 18),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64, height: 64,
            decoration: BoxDecoration(
              border: Border.all(color: ZKColors.border),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.folder_off_outlined, color: ZKColors.textDim, size: 28),
          ),
          const SizedBox(height: 16),
          Text('VAULT IS EMPTY', style: ZKText.label(color: ZKColors.textDim)),
          const SizedBox(height: 6),
          Text('Upload your first encrypted file above',
              style: ZKText.body(color: ZKColors.textDim, size: 13)),
        ],
      ),
    );
  }
}