import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class RegisterScreen extends StatefulWidget {
  @override
  _RegisterScreenState createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;

  // --- HÀM XỬ LÝ ĐĂNG KÝ ---
  Future<void> _handleRegister() async {
    // 1. Kiểm tra nhập liệu cơ bản
    if (_nameController.text.isEmpty || _emailController.text.isEmpty || _passwordController.text.isEmpty) {
      _showSnackBar("Vui lòng điền đầy đủ thông tin!");
      return;
    }

    setState(() => _isLoading = true);

    try {
      final response = await http.post(
        Uri.parse("http://localhost:5000/api/auth/register"),
        headers: {"Content-Type": "application/json"},
        body: json.encode({
          "fullName": _nameController.text,
          "email": _emailController.text,
          "password": _passwordController.text,
        }),
      );

      final data = json.decode(response.body);

      if (response.statusCode == 201) {
        _showSnackBar("Đăng ký thành công! Mời bạn đăng nhập.");
        Navigator.pop(context); // Quay lại trang Login
      } else {
        _showSnackBar(data['message'] ?? "Đăng ký thất bại!");
      }
    } catch (e) {
      _showSnackBar("Lỗi kết nối Server!");
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _showSnackBar(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Tạo tài khoản mới"),
        backgroundColor: Colors.orange,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(30),
        child: Column(
          children: [
            Icon(Icons.person_add_alt_1, size: 80, color: Colors.orange),
            SizedBox(height: 20),
            Text(
              "Tham gia cộng đồng Review",
              style: TextStyle(fontSize: 18, color: Colors.grey.shade600),
            ),
            SizedBox(height: 40),

            // Các ô nhập liệu
            _buildInput(_nameController, "Họ và Tên", Icons.person),
            _buildInput(_emailController, "Email", Icons.email),
            _buildInput(_passwordController, "Mật khẩu", Icons.lock, isPassword: true),

            SizedBox(height: 30),

            _isLoading
                ? CircularProgressIndicator(color: Colors.orange)
                : SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: ElevatedButton(
                      onPressed: _handleRegister,
                      child: Text("ĐĂNG KÝ NGAY", style: TextStyle(fontSize: 16, color: Colors.white, fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
          ],
        ),
      ),
    );
  }

  Widget _buildInput(TextEditingController controller, String label, IconData icon, {bool isPassword = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: TextField(
        controller: controller,
        obscureText: isPassword,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: Colors.orange),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }
}