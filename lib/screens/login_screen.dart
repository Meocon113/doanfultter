import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  // CẬP NHẬT: Hàm callback bây giờ nhận 2 tham số (token và role)
  final Function(String token, String role) onLoginSuccess;
  
  LoginScreen({required this.onLoginSuccess});

  @override
  _LoginScreenState createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoggingIn = false;

  Future<void> _handleLogin() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      _showMsg("Vui lòng nhập đầy đủ email và mật khẩu");
      return;
    }

    setState(() => _isLoggingIn = true);
    
    try {
      final response = await http.post(
        Uri.parse("http://localhost:5000/api/auth/login"),
        headers: {"Content-Type": "application/json"},
        body: json.encode({
          "email": _emailController.text,
          "password": _passwordController.text
        }),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        // LẤY DỮ LIỆU TỪ API:
        String token = data['token'];
        String role = data['user']['role']; // Lấy role từ object user trả về

        // Trả cả 2 giá trị về cho AuthWrapper ở main.dart
        widget.onLoginSuccess(token, role);
        
      } else {
        // Xử lý lỗi đăng nhập (sai pass, mail...)
        final errorData = json.decode(response.body);
        _showMsg(errorData['message'] ?? "Email hoặc mật khẩu không chính xác!");
      }
    } catch (e) {
      _showMsg("Lỗi kết nối server! Hãy kiểm tra Backend.");
    } finally {
      setState(() => _isLoggingIn = false);
    }
  }

  void _showMsg(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: SingleChildScrollView( // Chống lỗi tràn màn hình khi hiện bàn phím
          padding: EdgeInsets.all(30),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.restaurant_menu, size: 80, color: Colors.orange),
              SizedBox(height: 10),
              Text(
                "HUTECH FOOD REVIEW", 
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.orange)
              ),
              SizedBox(height: 10),
              Text("Đăng nhập để tiếp tục", style: TextStyle(color: Colors.grey)),
              SizedBox(height: 40),
              
              TextField(
                controller: _emailController, 
                decoration: InputDecoration(
                  labelText: "Email", 
                  prefixIcon: Icon(Icons.email, color: Colors.orange),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))
                )
              ),
              SizedBox(height: 20),
              
              TextField(
                controller: _passwordController, 
                obscureText: true, 
                decoration: InputDecoration(
                  labelText: "Mật khẩu", 
                  prefixIcon: Icon(Icons.lock, color: Colors.orange),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))
                )
              ),
              SizedBox(height: 30),
              
              _isLoggingIn 
                ? CircularProgressIndicator(color: Colors.orange)
                : SizedBox(
                    width: double.infinity, 
                    height: 55,
                    child: ElevatedButton(
                      onPressed: _handleLogin,
                      child: Text("ĐĂNG NHẬP", style: TextStyle(fontSize: 16, color: Colors.white, fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))
                      ),
                    ),
                  ),
              SizedBox(height: 20),
              TextButton(
                onPressed: () {
                  Navigator.push(
                    context, 
                    MaterialPageRoute(builder: (context) => RegisterScreen())
                  );
                },
                child: Text(
                  "Chưa có tài khoản? Đăng ký ngay",
                  style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}