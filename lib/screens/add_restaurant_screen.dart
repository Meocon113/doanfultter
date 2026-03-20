import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:io'; // Cần thiết để xử lý File ảnh
import 'package:image_picker/image_picker.dart'; // Thư viện chụp ảnh
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

class AddRestaurantScreen extends StatefulWidget {
  @override
  _AddRestaurantScreenState createState() => _AddRestaurantScreenState();
}

class _AddRestaurantScreenState extends State<AddRestaurantScreen> {
  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _latController = TextEditingController();
  final _lngController = TextEditingController();

  // --- BIẾN XỬ LÝ ẢNH ---
  File? _pickedImage; 
  final ImagePicker _picker = ImagePicker();
  bool _isLoading = false;

  // --- HÀM MỞ CAMERA CHỤP ẢNH ---
  Future<void> _takePicture() async {
    final XFile? image = await _picker.pickImage(
      source: ImageSource.camera, // Mở camera
      maxWidth: 600, // Thu nhỏ ảnh cho nhẹ server
    );

    if (image == null) return;

    setState(() {
      _pickedImage = File(image.path);
    });
  }

  // 1. Hàm lấy vị trí GPS hiện tại (Cách 1)
  Future<void> _getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    // Kiểm tra dịch vụ định vị
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _showSnackBar("Vui lòng bật định vị trên điện thoại!");
      return;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }

    Position position = await Geolocator.getCurrentPosition();
    setState(() {
      _latController.text = position.latitude.toString();
      _lngController.text = position.longitude.toString();
    });
    _showSnackBar("Đã lấy tọa độ GPS hiện tại!");
  }

  // 2. Hàm chuyển Địa chỉ thành Tọa độ (Cách 3)
  Future<void> _getCoordinatesFromAddress() async {
    if (_addressController.text.isEmpty) return;
    
    try {
      List<Location> locations = await locationFromAddress(_addressController.text);
      if (locations.isNotEmpty) {
        setState(() {
          _latController.text = locations[0].latitude.toString();
          _lngController.text = locations[0].longitude.toString();
        });
        _showSnackBar("Đã tìm thấy tọa độ từ địa chỉ!");
      }
    } catch (e) {
      _showSnackBar("Không tìm thấy tọa độ cho địa chỉ này.");
    }
  }

  // --- HÀM GỬI DỮ LIỆU LÊN SERVER (MULTIPART) ---
  Future<void> submitData() async {
    if (_pickedImage == null) {
      _showSnackBar("Vui lòng chụp một tấm ảnh quán ăn!");
      return;
    }

    setState(() => _isLoading = true);
    
    try {
      // Vì có gửi File, chúng ta dùng MultipartRequest thay vì http.post thông thường
      var request = http.MultipartRequest(
        'POST', 
        Uri.parse("http://localhost:5000/api/restaurants")
      );

      // 1. Thêm các trường dữ liệu chữ
      request.fields['name'] = _nameController.text;
      request.fields['address'] = _addressController.text;
      request.fields['latitude'] = _latController.text;
      request.fields['longitude'] = _lngController.text;

      // 2. Thêm file ảnh (tên field phải trùng với upload.single('image') ở Backend)
      request.files.add(
        await http.MultipartFile.fromPath('image', _pickedImage!.path)
      );

      // 3. Gửi yêu cầu
      var response = await request.send();

      if (response.statusCode == 201) {
        Navigator.pop(context, true); // Thành công, quay về trang chủ
      } else {
        _showSnackBar("Lỗi server! Mã lỗi: ${response.statusCode}");
      }
    } catch (e) {
      _showSnackBar("Lỗi kết nối: $e");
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
      appBar: AppBar(title: Text("Đăng ký quán mới"), backgroundColor: Colors.orange),
      body: SingleChildScrollView( // Dùng cái này để không bị lỗi tràn màn hình khi hiện bàn phím
        padding: EdgeInsets.all(20),
        child: Column(
          children: [
            // --- KHUNG HIỂN THỊ ẢNH XEM TRƯỚC ---
            GestureDetector(
              onTap: _takePicture, // Nhấn vào khung cũng có thể chụp ảnh
              child: Container(
                height: 200,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: Colors.orange.withOpacity(0.5))
                ),
                child: _pickedImage == null
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.camera_alt, size: 50, color: Colors.orange),
                          Text("Chạm để chụp ảnh", style: TextStyle(color: Colors.orange)),
                        ],
                      )
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(15),
                        child: Image.file(_pickedImage!, fit: BoxFit.cover),
                      ),
              ),
            ),
            SizedBox(height: 20),

            // --- CÁC Ô NHẬP LIỆU ---
            _buildTextField(_nameController, "Tên quán ăn", Icons.store),
            
            // Ô nhập Địa chỉ có thêm nút "Check"
            _buildAddressField(),

            // Hai ô tọa độ để ReadOnly
            _buildTextField(_latController, "Vĩ độ (Latitude)", Icons.map, isNumber: true, isReadOnly: true),
            _buildTextField(_lngController, "Kinh độ (Longitude)", Icons.explore, isNumber: true, isReadOnly: true),

            // Thêm một nút bấm lấy vị trí GPS
            ElevatedButton.icon(
              onPressed: _getCurrentLocation,
              icon: Icon(Icons.my_location),
              label: Text("Lấy vị trí GPS hiện tại"),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.blue.shade50, foregroundColor: Colors.blue),
            ),
            
            SizedBox(height: 30),

            // --- NÚT GỬI ---
            _isLoading 
              ? CircularProgressIndicator(color: Colors.orange)
              : SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: submitData, 
                    child: Text("GỬI YÊU CẦU DUYỆT", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
                  ),
                ),
          ],
        ),
      ),
    );
  }

  // Widget hỗ trợ tạo TextField nhanh
  Widget _buildTextField(TextEditingController controller, String label, IconData icon, {bool isNumber = false, bool isReadOnly = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: TextField(
        controller: controller,
        readOnly: isReadOnly,
        keyboardType: isNumber ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: Colors.orange),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }

  // Widget riêng cho ô Địa chỉ có nút Check
  Widget _buildAddressField() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: TextField(
        controller: _addressController,
        decoration: InputDecoration(
          labelText: "Địa chỉ quán",
          prefixIcon: Icon(Icons.location_on, color: Colors.orange),
          suffixIcon: IconButton(
            icon: Icon(Icons.search, color: Colors.blue),
            onPressed: _getCoordinatesFromAddress, // Bấm để tìm tọa độ từ địa chỉ vừa nhập
          ),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }
}