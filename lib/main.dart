import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb; // Quan trọng để kiểm tra Web
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';

void main() async {
  // 1. Đảm bảo các dịch vụ hệ thống của Flutter đã sẵn sàng
  WidgetsFlutterBinding.ensureInitialized();
  
  try {
    // 2. KHỞI TẠO FIREBASE 
    // Nếu là Web, nó sẽ tự đọc thông tin từ file index.html bạn đã dán
    // Nếu là Android, nó sẽ tự tìm file google-services.json
    await Firebase.initializeApp();
    print("🚀 Firebase đã sẵn sàng trên ${kIsWeb ? 'Web' : 'Android'}!");
  } catch (e) {
    print("❌ Lỗi khởi tạo Firebase: $e");
  }
  
  runApp(MaterialApp(
    title: "Food Review App",
    home: AuthWrapper(),
    debugShowCheckedModeBanner: false,
    theme: ThemeData(primarySwatch: Colors.orange), // Tone màu cam chủ đạo của bạn
  ));
}

class AuthWrapper extends StatefulWidget {
  @override
  _AuthWrapperState createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  String? _token;
  String? _role;
  bool _isChecking = true;

  @override
  void initState() {
    super.initState();
    _checkLoginStatus();
  }

  // Tự động kiểm tra trạng thái đăng nhập khi mở App
  Future<void> _checkLoginStatus() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _token = prefs.getString('user_token'); 
      _role = prefs.getString('user_role');   
      _isChecking = false;
    });
  }

  // Xử lý khi Đăng nhập thành công
  Future<void> _handleLoginSuccess(String token, String role) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_token', token);
    await prefs.setString('user_role', role);
    
    setState(() {
      _token = token;
      _role = role;
    });
  }

  // Xử lý khi Đăng xuất
  Future<void> _handleLogout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear(); 
    
    setState(() {
      _token = null;
      _role = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isChecking) {
      return Scaffold(
        body: Center(child: CircularProgressIndicator(color: Colors.orange)),
      );
    }

    if (_token == null) {
      return LoginScreen(onLoginSuccess: _handleLoginSuccess);
    } else {
      return HomeScreen(
        token: _token!, 
        role: _role ?? 'USER', 
        onLogout: _handleLogout,
      );
    }
  }
}