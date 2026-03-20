import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'add_restaurant_screen.dart';
import 'my_posts_screen.dart';
import 'restaurant_detail_screen.dart';
import 'package:url_launcher/url_launcher.dart'; // Import thư viện mới
import 'favorites_screen.dart';

class HomeScreen extends StatefulWidget {
  final String token;
  final String role; // Nhận Role từ main.dart
  final VoidCallback onLogout;

  HomeScreen({required this.token, required this.role, required this.onLogout});

  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final String baseUrl = "http://localhost:5000/api/restaurants";
  List restaurants = [];
  bool isLoading = true;
  String _searchQuery = "";
  String _currentSort = "newest"; // Mặc định là mới nhất
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    fetchRestaurants(); 
  }

  // 1. Hàm lấy danh sách quán ăn
  Future<void> fetchRestaurants() async {
    setState(() => isLoading = true);
    try {
      // Gửi kèm q và sort lên Server
      final url = "$baseUrl?q=$_searchQuery&sort=$_currentSort";
      
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        setState(() {
          restaurants = json.decode(response.body);
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() => isLoading = false);
      _showSnackBar("Không thể kết nối đến máy chủ!");
    }
  }

  // Hàm giả lập _showFilterDialog (Đợi bước 2.4)
  void _showFilterDialog() {
    _showSnackBar("Tính năng Lọc chi tiết sẽ ra mắt ở bước sau!");
  }

  // 3. Hàm Xóa quán ăn (Dành riêng cho Admin)
  Future<void> _deleteRestaurant(int id) async {
    try {
      final response = await http.delete(
        Uri.parse("$baseUrl/$id"),
        headers: {
          "Authorization": "Bearer ${widget.token}", // Gửi token để Backend kiểm tra quyền Admin
        },
      );

      if (response.statusCode == 200) {
        _showSnackBar("Đã xóa quán ăn thành công!");
        fetchRestaurants(); // Load lại danh sách
      } else {
        _showSnackBar("Lỗi: Không thể xóa quán ăn này.");
      }
    } catch (e) {
      _showSnackBar("Lỗi kết nối khi xóa!");
    }
  }

  // 4. Hộp thoại xác nhận xóa
  void _confirmDelete(int id, String name) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Xác nhận xóa"),
        content: Text("Bạn có chắc muốn xóa quán '$name' không?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text("HỦY")),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _deleteRestaurant(id);
            },
            child: Text("XÓA", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Future<void> _updateStatus(int id, String newStatus) async {
    try {
      final response = await http.patch(
        Uri.parse("$baseUrl/$id/status"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer ${widget.token}", // Gửi Token để chứng minh quyền Admin
        },
        body: json.encode({"status": newStatus}),
      );

      if (response.statusCode == 200) {
        _showSnackBar("Đã cập nhật trạng thái thành công!");
        fetchRestaurants(); // Tải lại danh sách để cập nhật màu sắc/nút
      } else {
        _showSnackBar("Lỗi: Không thể cập nhật trạng thái.");
      }
    } catch (e) {
      _showSnackBar("Lỗi kết nối khi cập nhật!");
    }
  }

  Future<void> _openMap(double lat, double lng) async {
    // Tạo URL theo chuẩn Google Maps: geo:lat,lng hoặc link https
    final String googleMapsUrl = "https://www.google.com/maps/search/?api=1&query=$lat,$lng";
    final Uri url = Uri.parse(googleMapsUrl);

    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication); // Mở ứng dụng Maps ngoài
    } else {
      _showSnackBar("Không thể mở bản đồ!");
    }
  }

  void _showSnackBar(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Đăng xuất"),
        content: Text("Bạn có chắc chắn muốn thoát khỏi hệ thống không?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text("HỦY")),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              widget.onLogout();
            },
            child: Text("THOÁT", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.orange,
        elevation: 0,
        title: Text("Khám Phá", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        actions: [
          IconButton(
            icon: Icon(Icons.bookmarks, color: Colors.white),
            tooltip: "Quán đã lưu",
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => FavoritesScreen(token: widget.token)),
              );
            },
          ),
          IconButton(
            icon: Icon(Icons.person, color: Colors.white),
            tooltip: "Quán của tôi",
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => MyPostsScreen(token: widget.token)),
              );
            },
          ),
          IconButton(
            icon: Icon(Icons.refresh, color: Colors.white),
            onPressed: () {
              _searchController.clear();
              fetchRestaurants();
            },
          ),
          IconButton(
            icon: Icon(Icons.logout, color: Colors.white),
            onPressed: _confirmLogout,
          ),
        ],
      ),
      body: isLoading
          ? Center(child: CircularProgressIndicator(color: Colors.orange))
          : Column(
              children: [
                // --- THANH TÌM KIẾM ---
                Padding(
                  padding: const EdgeInsets.all(10.0),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            hintText: "Tìm quán ăn, địa chỉ...",
                            prefixIcon: Icon(Icons.search),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(30)),
                            contentPadding: EdgeInsets.zero,
                          ),
                          onSubmitted: (value) {
                            setState(() => _searchQuery = value);
                            fetchRestaurants(); // Tìm kiếm khi nhấn Enter
                          },
                        ),
                      ),
                      
                      // --- NÚT LỌC (Filter) ---
                      IconButton(
                        icon: Icon(Icons.tune, color: Colors.orange),
                        onPressed: () => _showFilterDialog(), // Mở bảng chọn kiểu lọc
                      ),
                    ],
                  ),
                ),
                
                // Hiển thị các "Chip" để người dùng biết đang lọc theo cái gì
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    children: [
                      FilterChip(
                        label: Text("Mới nhất"),
                        selected: _currentSort == 'newest',
                        selectedColor: Colors.orange.shade100,
                        onSelected: (bool selected) {
                          setState(() => _currentSort = 'newest');
                          fetchRestaurants();
                        },
                      ),
                      SizedBox(width: 10),
                      FilterChip(
                        label: Text("Phổ biến nhất"),
                        selected: _currentSort == 'popular',
                        selectedColor: Colors.orange.shade100,
                        onSelected: (bool selected) {
                          setState(() => _currentSort = 'popular');
                          fetchRestaurants();
                        },
                      ),
                    ],
                  ),
                ),
                
                // Danh sách
                Expanded(
                  child: restaurants.isEmpty
                      ? Center(child: Text("Không tìm thấy quán nào!"))
                      : RefreshIndicator(
                          onRefresh: fetchRestaurants,
                          child: ListView.builder(
                    itemCount: restaurants.length,
                    itemBuilder: (context, index) {
                      final item = restaurants[index];
                      final bool isApproved = item['ApprovalStatus'] == 'APPROVED';

                      return Card(
                        elevation: 2,
                        margin: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        child: ListTile(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => RestaurantDetailScreen(
                                  restaurant: item, // Truyền toàn bộ dữ liệu quán qua
                                  token: widget.token, // Truyền Token để Admin/User có thể Like
                                ),
                              ),
                            );
                          },
                          leading: Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              color: Colors.orange.shade50,
                            ),
                            child: item['ImageUrl'] != null
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.network(
                                      "http://localhost:5000/uploads/${item['ImageUrl']}", // Đường dẫn ảnh từ server
                                      fit: BoxFit.cover,
                                      errorBuilder: (context, error, stackTrace) => Icon(Icons.restaurant, color: Colors.orange), // Nếu lỗi ảnh thì hiện icon
                                    ),
                                  )
                                : Icon(Icons.restaurant, color: Colors.orange), // Nếu không có ảnh thì hiện icon
                          ),
                          title: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item['Name'].toString().toUpperCase(),
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                              // Dòng chữ thể hiện tính "Mạng xã hội"
                              Row(
                                children: [
                                  Icon(Icons.account_circle, size: 12, color: Colors.grey),
                                  SizedBox(width: 4),
                                  Text(
                                    "Chia sẻ bởi: ${item['AuthorName'] ?? 'Ẩn danh'}",
                                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontStyle: FontStyle.italic),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          // Khi nhấn vào địa chỉ thì mở bản đồ
                          subtitle: InkWell(
                            onTap: () => _openMap(
                              double.parse(item['Latitude'].toString()), 
                              double.parse(item['Longitude'].toString())
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.location_on, size: 14, color: Colors.orange),
                                SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    item['Address'].toString().replaceAll('&#x2F;', '/'),
                                    style: TextStyle(color: Colors.blue, decoration: TextDecoration.underline),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // PHÂN QUYỀN Ở ĐÂY:
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // 1. Nếu là quán đang chờ duyệt (PENDING) và là ADMIN -> Hiện nút Duyệt/Từ chối
                              if (item['ApprovalStatus'] == 'PENDING' && widget.role == 'ADMIN') ...[
                                IconButton(
                                  icon: Icon(Icons.check_circle_outline, color: Colors.green),
                                  tooltip: 'Duyệt quán',
                                  onPressed: () => _updateStatus(item['RestaurantID'], 'APPROVED'),
                                ),
                                IconButton(
                                  icon: Icon(Icons.highlight_off, color: Colors.red),
                                  tooltip: 'Từ chối',
                                  onPressed: () => _updateStatus(item['RestaurantID'], 'REJECTED'),
                                ),
                              ] 
                              // 2. Nếu đã duyệt hoặc là USER thường -> Chỉ hiện chấm tròn trạng thái
                              else ...[
                                Icon(
                                  Icons.circle, 
                                  color: item['ApprovalStatus'] == 'APPROVED' ? Colors.green : Colors.grey, 
                                  size: 12
                                ),
                              ],

                              // Nút Xóa (Dành cho Admin)
                              if (widget.role == 'ADMIN') 
                                IconButton(
                                  icon: Icon(Icons.delete_outline, color: Colors.red.shade300),
                                  onPressed: () => _confirmDelete(item['RestaurantID'], item['Name']),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ), // Đóng Expanded
            ], // Đóng children
          ), // Đóng Column
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          bool? result = await Navigator.push(context, MaterialPageRoute(builder: (context) => AddRestaurantScreen()));
          if (result == true) fetchRestaurants();
        },
        child: Icon(Icons.add, color: Colors.white),
        backgroundColor: Colors.orange,
      ),
    );
  }
}