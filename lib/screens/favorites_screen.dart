import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'restaurant_detail_screen.dart'; // Để nhấn vào xem chi tiết
import 'package:url_launcher/url_launcher.dart';

class FavoritesScreen extends StatefulWidget {
  final String token;

  FavoritesScreen({required this.token});

  @override
  _FavoritesScreenState createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  List _favoriteRestaurants = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchFavorites();
  }

  // Gọi API lấy danh sách yêu thích
  Future<void> _fetchFavorites() async {
    try {
      final response = await http.get(
        Uri.parse("http://10.0.2.2:5000/api/favorites"), // Thay bằng IP của bạn nếu dùng máy thật
        headers: {
          "Authorization": "Bearer ${widget.token}",
        },
      );

      if (response.statusCode == 200) {
        setState(() {
          _favoriteRestaurants = json.decode(response.body);
          _isLoading = false;
        });
      }
    } catch (e) {
      print("Lỗi lấy danh sách yêu thích: $e");
      setState(() => _isLoading = false);
    }
  }

  // Hàm mở bản đồ (tái sử dụng logic cũ)
  Future<void> _openMap(String lat, String lng) async {
    final Uri url = Uri.parse("https://www.google.com/maps/search/?api=1&query=$lat,$lng");
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Quán ăn đã lưu"),
        backgroundColor: Colors.orange,
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator())
          : _favoriteRestaurants.isEmpty
              ? _buildEmptyState()
              : RefreshIndicator(
                  onRefresh: _fetchFavorites,
                  child: ListView.builder(
                    itemCount: _favoriteRestaurants.length,
                    itemBuilder: (context, index) {
                      final item = _favoriteRestaurants[index];
                      return Card(
                        margin: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        elevation: 2,
                        child: ListTile(
                          onTap: () {
                            // Nhấn vào để xem chi tiết quán
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => RestaurantDetailScreen(
                                  restaurant: item,
                                  token: widget.token,
                                ),
                              ),
                            ).then((_) => _fetchFavorites()); // Tải lại danh sách khi quay về
                          },
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: item['ImageUrl'] != null
                                ? Image.network(
                                    "http://10.0.2.2:5000/uploads/${item['ImageUrl']}",
                                    width: 60, height: 60, fit: BoxFit.cover,
                                  )
                                : Container(width: 60, height: 60, color: Colors.grey[300], child: Icon(Icons.restaurant)),
                          ),
                          title: Text(item['Name'].toString().toUpperCase(), style: TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text("Bởi: ${item['AuthorName'] ?? 'Người dùng'}", style: TextStyle(fontSize: 12, color: Colors.grey)),
                              SizedBox(height: 4),
                              InkWell(
                                onTap: () => _openMap(item['Latitude'].toString(), item['Longitude'].toString()),
                                child: Text(
                                  item['Address'],
                                  style: TextStyle(color: Colors.blue, fontSize: 13, decoration: TextDecoration.underline),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          trailing: Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
                        ),
                      );
                    },
                  ),
                ),
    );
  }

  // Giao diện khi chưa có quán nào được lưu
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.bookmark_border, size: 80, color: Colors.grey[400]),
          SizedBox(height: 10),
          Text("Bạn chưa lưu quán ăn nào!", style: TextStyle(color: Colors.grey[600], fontSize: 16)),
          TextButton(onPressed: () => Navigator.pop(context), child: Text("Khám phá ngay")),
        ],
      ),
    );
  }
}